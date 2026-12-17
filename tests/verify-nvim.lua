-- Run only in a disposable VM, with its normal Neovim config:
-- Use a real terminal: mason-lspconfig skips auto-install in headless mode.
-- nvim '+luafile /path/to/rig/tests/verify-nvim.lua'
local function verify()
    local ok, err = pcall(function()
        local registry = require('mason-registry')
        local packages = {
            'bash-language-server', 'clang-format', 'clangd', 'goimports',
            'gopls', 'lua-language-server', 'basedpyright', 'ruff', 'shfmt',
            'stylua', 'tree-sitter-cli', 'zls',
        }
        local parsers = {
            'c', 'cpp', 'go', 'lua', 'python', 'ruby', 'rust', 'zig',
            'bash', 'vim', 'vimdoc', 'diff', 'gitcommit',
        }
        local function missing()
            local result = {}
            for _, package in ipairs(packages) do
                if not registry.is_installed(package) then
                    table.insert(result, 'Mason: ' .. package)
                end
            end
            for _, parser in ipairs(parsers) do
                if vim.fn.filereadable(vim.fn.stdpath('data') .. '/site/parser/' .. parser .. '.so') == 0 then
                    table.insert(result, 'parser: ' .. parser)
                end
            end
            return result
        end
        assert(vim.wait(600000, function() return #missing() == 0 end, 1000),
            'Installation incomplete: ' .. table.concat(missing(), ', '))
        for _, parser in ipairs(parsers) do
            vim.treesitter.language.add(parser)
        end
        assert(vim.fn.executable('python3') == 1, 'python3 missing')
        assert(vim.fn.executable('tree-sitter') == 1, 'tree-sitter missing')
        assert(vim.fn.executable('basedpyright-langserver') == 1, 'basedpyright missing')
        assert(vim.v.errmsg == '', vim.v.errmsg)
        print('PASS: all 12 Mason packages installed; all 13 parsers load; no startup error')
    end)
    if not ok then
        vim.fn.writefile({ tostring(err) }, '/tmp/rig-nvim-result')
        io.stderr:write(tostring(err) .. '\n')
        vim.cmd('cquit 1')
    else
        vim.fn.writefile({ 'PASS: all 12 Mason packages installed; all 13 parsers load; no startup error' }, '/tmp/rig-nvim-result')
        vim.cmd('qa!')
    end
end

-- Startup commands run before VimEnter. Waiting earlier can block Mason's
-- own VimEnter handler, creating an artificial installation deadlock.
if vim.v.vim_did_enter == 1 then
    vim.schedule(verify)
else
    vim.api.nvim_create_autocmd('VimEnter', {
        once = true,
        callback = function() vim.schedule(verify) end,
    })
end
