project(
  'sushi-md',
  'c',
  version: '0.1.0',
  license: 'GPL-2.0-or-later',
  default_options: [
    'c_std=c99',
    'warning_level=2',
    'werror=true',
  ],
)

standalone = get_option('standalone')

md4c_html_dep = dependency(
  'md4c-html',
  version: '>= 0.4.0',
  static: standalone,
)

plugin_datadir = get_option('datadir') / 'sushi' / 'plugins-1'
helper_install_dir = standalone ? plugin_datadir : get_option('bindir')

md_renderer = executable(
  'sushi-md-html',
  'src/sushi-md-html.c',
  dependencies: [md4c_html_dep],
  link_args: standalone ? ['-static'] : [],
  install: true,
  install_dir: helper_install_dir,
)

renderer_bin = standalone ? 'sushi-md-html' : (get_option('prefix') / helper_install_dir / 'sushi-md-html')

plugin_conf = configuration_data()
plugin_conf.set('MD_RENDERER_BIN', renderer_bin)

markdown_plugin = configure_file(
  input: 'src/markdown.js.in',
  output: 'markdown.js',
  configuration: plugin_conf,
  install: true,
  install_dir: standalone ? plugin_datadir : get_option('libdir') / 'sushi' / 'plugins-1',
)

if not standalone
  # Also install into datadir for XDG_DATA_HOME (~/.local/share/sushi/plugins-1) linking.
  install_data(
    markdown_plugin,
    install_dir: plugin_datadir,
  )
endif

python3 = find_program('python3', required: false)
if python3.found()
  test(
    'renderer-tests',
    python3,
    args: [
      files('tests/test_renderer.py'),
      md_renderer,
      markdown_plugin,
    ],
  )
endif
