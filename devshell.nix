{
  mkShell,
  nixd,
  alejandra,
  python3,
  basedpyright,
  ruff,
  bash-language-server,
  prettierd,
  jq,
  git,
}:
mkShell {
  name = "yabridge-flake dev shell";
  packages = [
    nixd
    alejandra
    (python3.withPackages (ps: [ps.tomlkit]))
    basedpyright
    ruff
    bash-language-server
    prettierd
    jq
    git
  ];
}
