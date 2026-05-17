local M = {}

M.levels = {
    INFO = vim.log.levels.INFO,
    WARN = vim.log.levels.WARN,
    ERROR = vim.log.levels.ERROR,
    DEBUG = vim.log.levels.DEBUG,
}

function M.notify(msg, level)
    level = level or M.levels.INFO
    vim.schedule(function()
        vim.notify(string.format("[cmantic] %s", msg), level)
    end)
end

function M.info(msg) M.notify(msg, M.levels.INFO) end
function M.warn(msg) M.notify(msg, M.levels.WARN) end
function M.error(msg) M.notify(msg, M.levels.ERROR) end
function M.debug(msg) M.notify(msg, M.levels.DEBUG) end

return M
