return {
  -- LSP configuration
  {
    'neovim/nvim-lspconfig',
    dependencies = {
      -- Delay before displaying diagnostics
      {
        'yorickpeterse/nvim-dd',
        main = 'dd',
        opts = {},
      },
    },
    event = { 'VeryLazy' },
    -- stylua: ignore
    keys = {
      { '<leader>li', '<cmd>checkhealth vim.lsp<cr>', desc = 'LSP information' },
      { '<leader>lt', '<cmd>lsp stop<cr>', desc = 'Stop LSP servers' },
      { '<leader>lr', '<cmd>lsp restart<cr>', desc = 'Restart LSP servers' },
      { '<leader>ll', function() vim.cmd(string.format('tabnew %s', vim.lsp.log.get_filename())) end, desc = 'LSP log' },
      { '<leader>lwa', vim.lsp.buf.add_workspace_folder, desc = 'Add workspace folder' },
      { '<leader>lwr', vim.lsp.buf.remove_workspace_folder, desc = 'Remove workspace folder' },
      {
        '<leader>lwl',
        function()
          print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
        end,
        desc = 'List workspace folders',
      },
    },
    config = function()
      -- Adapted from https://github.com/neovim/nvim-lspconfig/blob/443d92c6bea761ab54cdde46fb197a2b4d614bdd/lsp/tsc.lua
      local tsc_bin_cache = {}

      local function supports_lsp(bin)
        if vim.fn.executable(bin) ~= 1 then
          return false
        end

        local out = vim.system({ bin, '--version' }, { text = true }):wait()
        local version = vim.version.parse(out.stdout or '')

        return out.code == 0 and version ~= nil and version.major >= 7
      end

      local servers = {
        astro = {},
        clangd = {},
        cssls = {},
        gopls = {
          settings = {
            hints = {
              assignVariableTypes = true,
              compositeLiteralFields = true,
              constantValues = true,
              functionTypeParameters = true,
              parameterNames = true,
              rangeVariableTypes = true,
            },
          },
        },
        html = {},
        jsonls = {
          settings = {
            json = {
              validate = { enable = true },
              format = { enable = true },
            },
          },
          before_init = function(_, config)
            -- Can't assign new table because of
            -- https://github.com/neovim/neovim/issues/27740#issuecomment-1978629315
            config.settings.json.schemas = config.settings.json.schemas or {}
            vim.list_extend(config.settings.json.schemas, require('schemastore').json.schemas())
          end,
        },
        lua_ls = {
          settings = {
            Lua = {
              runtime = {
                version = 'LuaJIT',
                path = {
                  'lua/?.lua',
                  'lua/?/init.lua',
                },
              },
              workspace = {
                checkThirdParty = false,
                library = {
                  vim.env.VIMRUNTIME,
                  vim.api.nvim_get_runtime_file('', true),
                },
              },
              format = { enable = false },
              telemetry = { enable = false },
            },
          },
        },
        nixd = {
          settings = {
            nixd = {
              formatting = {
                command = { 'alejandra' },
              },
            },
          },
        },
        oxfmt = {},
        oxlint = {},
        pyright = {},
        tailwindcss = {},
        tsc = {
          cmd = function(dispatchers, config)
            local cmd = tsc_bin_cache[(config or {}).root_dir] or 'tsc'
            return vim.lsp.rpc.start({ cmd, '--lsp', '--stdio' }, dispatchers)
          end,
          root_dir = function(bufnr, on_dir)
            local root_markers = { 'package-lock.json', 'yarn.lock', 'pnpm-lock.yaml', 'bun.lockb', 'bun.lock' }
            root_markers = vim.fn.has 'nvim-0.11.3' == 1 and { root_markers, { '.git' } }
              or vim.list_extend(root_markers, { '.git' })

            local deno_root = vim.fs.root(bufnr, { 'deno.json', 'deno.jsonc' })
            local deno_lock_root = vim.fs.root(bufnr, { 'deno.lock' })
            local project_root = vim.fs.root(bufnr, root_markers)
            if deno_lock_root and (not project_root or #deno_lock_root > #project_root) then
              return
            end
            if deno_root and (not project_root or #deno_root >= #project_root) then
              return
            end

            local root = project_root or vim.fn.getcwd()
            if tsc_bin_cache[root] then
              return on_dir(root)
            end

            local bins = {}
            for _, bin in ipairs { 'tsrs', 'tsc', 'tsgo' } do
              bins[#bins + 1] = vim.fs.joinpath(root, 'node_modules/.bin', bin)
              bins[#bins + 1] = bin
            end

            for _, bin in ipairs(bins) do
              if supports_lsp(bin) then
                tsc_bin_cache[root] = bin
                return on_dir(root)
              end
            end

            vim.notify('tsc: no binary supporting `--lsp` found (requires TypeScript 7.0+)', vim.log.levels.WARN)
          end,
          -- Use oxfmt for formatting instead.
          on_init = function(client)
            client.server_capabilities.documentFormattingProvider = false
            client.server_capabilities.documentRangeFormattingProvider = false
          end,
        },
        yamlls = {
          settings = {
            yaml = {
              validate = { enable = true },
              format = { enable = true },
              schemastore = {
                -- Using the schemastore plugin instead.
                enable = false,
                url = '',
              },
            },
          },
          before_init = function(_, config)
            -- Can't assign new table because of
            -- https://github.com/neovim/neovim/issues/27740#issuecomment-1978629315
            config.settings.yaml.schemas = config.settings.yaml.schemas or {}
            vim.list_extend(config.settings.yaml.schemas, require('schemastore').yaml.schemas())
          end,
        },
        zizmor = {},
        zls = {},
      }

      for server_name, config in pairs(servers) do
        vim.lsp.config(server_name, config)
        vim.lsp.enable(server_name)
      end
    end,
  },

  -- LSP status
  {
    'j-hui/fidget.nvim',
    event = { 'LspAttach' },
    opts = {
      progress = {
        poll_rate = 0.5,
        ignore_empty_message = true,
      },
    },
  },

  -- Incremental rename
  {
    'smjonas/inc-rename.nvim',
    cmd = { 'IncRename' },
    keys = {
      {
        '<leader>cr',
        function()
          return ':IncRename ' .. vim.fn.expand '<cword>'
        end,
        desc = 'Rename variable',
        expr = true,
      },
    },
    opts = {},
  },

  -- Code actions preview
  {
    'aznhe21/actions-preview.nvim',
    dependencies = { 'nvim-telescope/telescope.nvim' },
    -- stylua: ignore
    keys = {
      { '<leader>ca', function() require('actions-preview').code_actions() end, mode = { 'n', 'x' }, desc = 'Code actions' },
    },
    opts = function()
      return {
        telescope = {
          sorting_strategy = 'ascending',
          layout_strategy = 'vertical',
          layout_config = {
            width = 0.8,
            height = 0.9,
            prompt_position = 'top',
            preview_cutoff = 20,
            preview_height = function(_, _, max_lines)
              return max_lines - 15
            end,
          },
        },
      }
    end,
  },

  -- Rust
  {
    'mrcjkb/rustaceanvim',
    version = '^8',
    lazy = false,
  },

  -- JSON schemas
  {
    'b0o/SchemaStore.nvim',
    -- Loaded by jsonls/yamlls when needed.
    lazy = true,
  },
}
