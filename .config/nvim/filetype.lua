vim.filetype.add({
  extension = {
    gotmpl = 'gotmpl',
  },
  filename = {
    ['.bashrc_local'] = 'sh',
    ['.env.development'] = 'sh',
    -- docker_compose_language_service attaches only to this filetype, which Neovim doesn't detect.
    ['compose.yaml'] = 'yaml.docker-compose',
    ['compose.yml'] = 'yaml.docker-compose',
    ['docker-compose.yaml'] = 'yaml.docker-compose',
    ['docker-compose.yml'] = 'yaml.docker-compose',
  },
  pattern = {
    ['.*%.spec%.ts%.snap'] = 'typescript',
  },
})
