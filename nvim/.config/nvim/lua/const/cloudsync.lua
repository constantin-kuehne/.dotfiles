-- OneDrive (via macOS File Provider) swaps a file a few seconds after you save it:
-- the content stays identical, but the inode changes and the mtime shifts by a
-- few nanoseconds (it is round-tripped through a float). Neovim compares mtimes
-- to the nanosecond, so on the next :w it asks
--   "WARNING: The file has been changed since reading it!!!
--    Do you really want to write to it (y/n)?"
-- and when you return to Neovim with unsaved edits it may show W12.
--
-- Only for files under ~/Library/CloudStorage/OneDrive-Personal, this module
--   * remembers the bytes and mtime of the file whenever Neovim reads/writes it,
--   * before a :w, if the bytes on disk are still identical, puts the mtime back
--     to the value Neovim recorded (the write replaces the file right after),
--   * silences the W12/W11 check when only the metadata changed.
-- If the content on disk really changed (another device, another program) you
-- still get Neovim's normal prompts.
local M = {}

local uv = vim.uv or vim.loop

-- Neovim offers no way to refresh its recorded mtime for a modified buffer, and
-- vim.uv.fs_utime() takes seconds as a float (the very precision loss we are
-- undoing), so set the mtime with nanosecond precision through utimensat().
local set_mtime
do
    local has_ffi, ffi = pcall(require, "ffi")
    if has_ffi and jit and jit.os == "OSX" then
        pcall(ffi.cdef, [[
            typedef struct { long tv_sec; long tv_nsec; } cloudsync_timespec;
            int utimensat(int fd, const char *path, const cloudsync_timespec times[2], int flag);
        ]])
        local AT_FDCWD, UTIME_OMIT = -2, -2 -- <sys/fcntl.h>, <sys/stat.h> on macOS
        set_mtime = function(path, mtime)
            local ok, rc = pcall(function()
                local ts = ffi.new("cloudsync_timespec[2]")
                ts[0].tv_sec, ts[0].tv_nsec = 0, UTIME_OMIT -- leave atime alone
                ts[1].tv_sec, ts[1].tv_nsec = mtime.sec, mtime.nsec
                return ffi.C.utimensat(AT_FDCWD, path, ts, 0)
            end)
            return ok and rc == 0
        end
    end
end

local function read(path)
    local f = io.open(path, "rb")
    if not f then
        return nil
    end
    local data = f:read("*a")
    f:close()
    return data
end

function M.setup(opts)
    opts = opts or {}

    local roots = {}
    for _, root in ipairs(opts.roots or { "~/Library/CloudStorage/OneDrive-Personal" }) do
        local real = uv.fs_realpath(vim.fn.expand(root))
        if real then
            table.insert(roots, real .. "/")
        end
    end

    local function synced_path(buf)
        if vim.bo[buf].buftype ~= "" then
            return nil
        end
        local real = uv.fs_realpath(vim.api.nvim_buf_get_name(buf))
        if not real then
            return nil
        end
        for _, root in ipairs(roots) do
            if real:sub(1, #root) == root then
                return real
            end
        end
        return nil
    end

    -- bufnr -> { path = realpath, content = bytes, mtime = {sec, nsec} } as Neovim last read/wrote it
    local known = {}
    local group = vim.api.nvim_create_augroup("CloudSyncTimestamps", { clear = true })

    vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost", "FileChangedShellPost" }, {
        group = group,
        callback = function(ev)
            local path = synced_path(ev.buf)
            local st = path and uv.fs_stat(path)
            known[ev.buf] = st and { path = path, content = read(path), mtime = st.mtime } or nil
        end,
    })

    vim.api.nvim_create_autocmd({ "BufUnload", "BufWipeout" }, {
        group = group,
        callback = function(ev)
            known[ev.buf] = nil
        end,
    })

    vim.api.nvim_create_autocmd("BufWritePre", {
        group = group,
        callback = function(ev)
            local k = known[ev.buf]
            if not (k and set_mtime) or uv.fs_realpath(ev.match) ~= k.path then
                return -- not a synced file, or writing to a different file
            end
            local st = uv.fs_stat(k.path)
            if st and (st.mtime.sec ~= k.mtime.sec or st.mtime.nsec ~= k.mtime.nsec)
                and read(k.path) == k.content then
                set_mtime(k.path, k.mtime)
            end
        end,
    })

    vim.api.nvim_create_autocmd("FileChangedShell", {
        group = group,
        callback = function(ev)
            local k = known[ev.buf]
            if k and vim.v.fcs_reason ~= "deleted" and read(k.path) == k.content then
                vim.v.fcs_choice = "" -- only metadata changed: nothing to do
            else
                vim.v.fcs_choice = "ask" -- real change: Neovim's default prompt
            end
        end,
    })
end

return M
