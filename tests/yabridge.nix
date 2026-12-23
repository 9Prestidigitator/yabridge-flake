{
  pkgs,
  inputs,
}: let
  inherit (inputs.self) homeModules;
  home = "/build/yabridge-test";
  evaluate = modules:
    (inputs.home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules =
        [
          {
            home = {
              username = "test";
              homeDirectory = home;
              stateVersion = "26.05";
            };
          }
        ]
        ++ modules;
    }).config;
  standalone = evaluate [homeModules.yabridge {programs.yabridge.enable = true;}];
  configured = evaluate [
    homeModules.default
    {
      programs.yabridge = {
        enable = true;
        wine.install = false;
        prefixes = {
          first.path = "${home}/wine";
          second = {
            path = "${home}/other";
            pluginPaths = ["Audio" "${home}/manual"];
          };
        };
        settings = {
          "*" = {group = "fallback";};
          "Z*" = {group = "first";};
          "A*" = {group = "second";};
        };
        settingsOrder = ["Z*"];
        formats.vst3 = {
          settings = {
            "Z*".disable_pipes = true;
            "A*".group = "override";
            "Other*".group = "third";
          };
          settingsOrder = ["Other*" "A*"];
        };
        formats.vst2.settings."*".group = "vst2";

        sync.force = true;
      };
    }
  ];
  settings = configured.home.file.".clap/yabridge/yabridge.toml".source;
  exclusive = sync:
    evaluate [
      homeModules.yabridge
      {
        programs.yabridge = {
          enable = true;
          managePluginPathsExclusively = true;
          prefixes.first.path = "${home}/wine";
          prefixes.second = {
            path = "${home}/other";
            pluginPaths = ["Audio"];
          };
          sync.enable = sync;
        };
      }
    ];
  allPaths = evaluate [
    homeModules.yabridge
    {
      programs.yabridge = {
        enable = true;
        managePluginPathsExclusively = true;
        prefixes.general.path = "${home}/wine";
        pluginPaths = pkgs.lib.concatMap (root:
          map (dir: "drive_c/${root}/${dir}") [
            "VstPlugins"
            "Steinberg/VstPlugins"
            "Common Files/VST2"
            "Common Files/VST3"
            "Common Files/CLAP"
          ]) ["Program Files" "Program Files (x86)"];
        sync.prune = true;
      };
    }
  ];
  wrappedCtl = builtins.head (builtins.filter (pkg: (pkg.name or "") == "yabridgectl") allPaths.home.packages);
  linked = evaluate [
    homeModules.yabridge
    {
      programs.yabridge = {
        enable = true;
        managePluginPathsExclusively = true;
        pluginPaths = ["${home}/linked"];
        sync.prune = true;
      };
    }
  ];
  exclusiveEmpty = evaluate [
    homeModules.yabridge
    {
      programs.yabridge = {
        enable = true;
        managePluginPathsExclusively = true;
        pluginPaths = [];
      };
    }
  ];
  changed = evaluate [
    homeModules.yabridge
    {
      programs.yabridge = {
        enable = true;
        runner.enable = false;
        pluginPaths = [];
        sync.prune = true;
      };
    }
  ];
  runners = cfg: builtins.filter (pkg: (pkg.name or "") == "yabridge-run") cfg.home.packages;
  runner = cfg: builtins.head (runners cfg);
  recordingWine = pkgs.runCommand "recording-wine" {} ''
    mkdir -p "$out/bin"
    for name in wine wineboot winepath wineserver winetricks; do
      (echo '#!${pkgs.python3}/bin/python3'; cat ${./yabridge-wine.py}) > "$out/bin/$name"
      chmod +x "$out/bin/$name"
    done
  '';
  provisioned = extra:
    evaluate [
      homeModules.yabridge
      {
        programs.yabridge =
          pkgs.lib.recursiveUpdate {
            enable = true;
            wine.install = false;
            wine.package = recordingWine;
            inherit (standalone.programs.yabridge) package ctlPackage;
            runner.enable = false;
            sync.enable = false;
            pluginPaths = [];
          }
          extra;
      }
    ];
  named = provisioned {
    prefixes.audio = {
      path = "${home}/Audio Prefix";
      initialize = true;
      winetricks = ["corefonts" "gdiplus" "corefonts"];
    };
    prefixes.legacy = {
      path = "${home}/legacy";
      winetricks = ["vcrun2010" "corefonts"];
    };
  };
  single = provisioned {
    wine.prefix = "${home}/legacy";
    wine.winetricks = ["corefonts" "vcrun2022"];
  };
  recording = extra:
    provisioned (pkgs.lib.recursiveUpdate {
        runner.enable = true;
        sync = {
          enable = true;
          force = true;
          prune = true;
        };
        ctlPackage = pkgs.writeShellScriptBin "yabridgectl" ''
          if [[ "$1" == sync && "$*" != *--help* ]]; then
            echo "$@" >> "$HOME/sync.log"
          fi
          exec ${standalone.programs.yabridge.ctlPackage}/bin/yabridgectl "$@"
        '';
        prefixes.first = {
          path = "${home}/Prefix One";
          pluginPaths = ["New Plugins"];
        };
        prefixes.second.path = "${home}/other";
      }
      extra);
  automatic = recording {};
  manual = recording {sync.enable = false;};
  optedIn = recording {
    sync.enable = false;
    runner.autoSync = true;
  };
  optedOut = recording {runner.autoSync = false;};
  custom = provisioned {
    ctl = {
      path = "${standalone.programs.yabridge.package}/lib";
      vst2Location = "inline";
      noVerify = true;
      blacklist = ["${home}/manual" "${home}/linked/Skip.dll" "${home}/future" "${home}/future"];
    };
    formats.clap.settings."*".group = "clap";
  };
  exclusiveBlacklist = provisioned {
    ctl = {
      blacklist = ["${home}/manual" "${home}/future"];
      manageBlacklistExclusively = true;
    };
  };
  reset = provisioned {
    ctl = {
      path = "auto";
      vst2Location = "centralized";
      noVerify = false;
      manageBlacklistExclusively = true;
    };
  };
  verification = recording {
    sync.verify = true;
    sync.verbose = true;
    sync.prune = false;
    # Keep the actual Wine compatibility probe out of the build sandbox.
    ctl.noVerify = true;
    ctl.blacklist = ["${home}/Prefix One/New Plugins/Skip.dll"];
  };
  disabled = evaluate [homeModules.yabridge {}];
in
  assert standalone.programs.yabridge.runner.autoSync;
  assert custom.home.file ? ".clap/yabridge/yabridge.toml";
  assert !(custom.home.file ? ".vst/yabridge/yabridge.toml");
  assert !(custom.home.file ? ".vst3/yabridge/yabridge.toml");
  assert runners disabled == [] && runners changed == [];
  assert !(disabled.home.activation ? yabridge);
  assert standalone.programs.yabridge.package == inputs.self.packages.x86_64-linux.yabridge-git;
  assert configured.programs.yabridge.enable;
  assert builtins.elem standalone.programs.yabridge.wine.package standalone.home.packages;
  assert !(builtins.elem configured.programs.yabridge.wine.package configured.home.packages);
  assert builtins.elem configured.programs.yabridge.package configured.home.packages;
  assert configured.programs.yabridge.package == standalone.programs.yabridge.package;
    pkgs.runCommand "yabridge-integration" {nativeBuildInputs = [pkgs.python3];} ''
      export HOME=${home} XDG_CONFIG_HOME=${home}/.config
      export VST_PATH=/nix/store/unwritable LXVST_PATH=/nix/store/unwritable CLAP_PATH=/nix/store/unwritable VST3_PATH=/nix/store/unwritable
      mkdir -p "$HOME"
      ${runner standalone}/bin/yabridge-run list | grep -F "$HOME/.wine"
      python3 ${./yabridge-runner.py} \
        ${runner automatic}/bin/yabridge-run ${runner manual}/bin/yabridge-run \
        ${runner optedIn}/bin/yabridge-run ${runner optedOut}/bin/yabridge-run
      vst="$HOME/wine/drive_c/Program Files/VstPlugins"
      mkdir -p "$vst" "$HOME/other/Audio" "$HOME/manual"
      cd "$HOME"
      cat > plugin.c <<'C'
      __declspec(dllexport) void *VSTPluginMain(void *host) { return 0; }
      __declspec(dllexport) void *GetPluginFactory(void) { return 0; }
      __declspec(dllexport) int clap_entry = 0;
      C
      ${pkgs.llvmPackages.clang-unwrapped}/bin/clang --target=x86_64-windows-msvc -c plugin.c -o plugin.obj
      ${pkgs.llvmPackages.lld}/bin/lld-link /dll /noentry /out:plugin.dll plugin.obj
      # A successful installer sync can create and prune a real wrapper.
      cp plugin.dll "Prefix One/New Plugins/Runner.dll"
      ${runner automatic}/bin/yabridge-run first "Setup & extras.EXE"
      test -f .vst/yabridge/Runner.so
      mv "Prefix One/New Plugins/Runner.dll" removed.dll
      ${runner automatic}/bin/yabridge-run first --no-sync "Setup & extras.EXE"
      test -f .vst/yabridge/Runner.so
      ${runner manual}/bin/yabridge-run first --sync "Setup & extras.EXE"
      test ! -e .vst/yabridge/Runner.so
      cp plugin.dll "$vst/Test.dll"
      cp plugin.dll other/Audio/Second.vst3
      cp plugin.dll other/Audio/Third.clap
      ctl=${configured.programs.yabridge.ctlPackage}/bin/yabridgectl
      "$ctl" add "$HOME/manual"
      run() { "$@"; }
      ${runner configured}/bin/yabridge-run first sync
      test -f .vst/yabridge/Test.so
      test ! -f .clap/yabridge/Third.clap
      ${configured.home.activation.yabridge.data}
      ${configured.home.activation.yabridge.data}
      "$ctl" list
      test "$("$ctl" list | wc -l)" = 7
      test -f .vst/yabridge/Test.so
      test -f .clap/yabridge/Third.clap
      test -f .vst3/yabridge/Second.vst3/Contents/x86_64-linux/Second.so
      echo keep > .vst3/yabridge/Second.vst3/user-data
      echo keep > .vst/yabridge/Unrelated.so
      echo keep > .clap/yabridge/Unrelated.clap
      echo keep > manual/Other.so
      echo keep > .vst/yabridge/yabridge.toml
      python3 -c 'import tomllib; assert list(tomllib.load(open("${settings}", "rb"))) == ["Z*", "A*", "*"]'
      ${changed.home.activation.yabridge.data}
      test "$("$ctl" list)" = "$HOME/manual"
      test ! -e .vst/yabridge/Test.so
      test ! -L .vst/yabridge/Test.dll
      test ! -e .vst3/yabridge/Second.vst3/Contents/x86_64-linux/Second.so
      test ! -e .clap/yabridge/Third.clap
      grep -Fx keep .vst3/yabridge/Second.vst3/user-data
      grep -Fx keep .vst/yabridge/Unrelated.so
      grep -Fx keep .clap/yabridge/Unrelated.clap
      grep -Fx keep .vst/yabridge/yabridge.toml
      grep -Fx keep manual/Other.so
      test -f "$vst/Test.dll"
      # A manually registered prefix provides the same VST3 as the new one.
      cp plugin.dll manual/Second.vst3
      "$ctl" add "$vst"
      ${runner standalone}/bin/yabridge-run default sync
      link=.vst3/yabridge/Second.vst3/Contents/x86_64-win/Second.vst3
      test "$(readlink "$link")" = "$HOME/manual/Second.vst3"
      ${(exclusive false).home.activation.yabridge.data}
      test "$("$ctl" list | wc -l)" = 6
      "$ctl" list | grep -Fx "$vst"
      "$ctl" list | grep -Fx "$HOME/other/Audio"
      test "$(readlink "$link")" = "$HOME/manual/Second.vst3"
      ${(exclusive true).home.activation.yabridge.data}
      test "$(readlink "$link")" = "$HOME/other/Audio/Second.vst3"
      test -f manual/Second.vst3
      # Returning to shared mode preserves the original manual VST2 entry.
      ${changed.home.activation.yabridge.data}
      test "$("$ctl" list)" = "$vst"
      ${exclusiveEmpty.home.activation.yabridge.data}
      test -z "$("$ctl" list)"
      test -f .vst/yabridge/Test.so
      test -f "$vst/Test.dll"
      # Register ten paths while nine are absent. Preserve CLI settings and comments.
      registry="$XDG_CONFIG_HOME/yabridgectl/config.toml"
      "$ctl" blacklist add "$HOME/manual"
      echo '# user comment' >> "$registry"
      cp "$registry" before.toml
      ${allPaths.home.activation.yabridge.data}
      test "$("$ctl" list | wc -l)" = 10
      test ! -e "wine/drive_c/Program Files (x86)"
      grep -Fx '# user comment' "$registry"
      python3 - "$registry" <<'PY'
      import sys, tomllib
      from pathlib import Path
      before, after = [tomllib.loads(Path(p).read_text()) for p in ["before.toml", sys.argv[1]]]
      before.pop("plugin_dirs")
      expected = {str(Path.home() / "wine/drive_c" / root / sub)
                  for root in ("Program Files", "Program Files (x86)")
                  for sub in ("VstPlugins", "Steinberg/VstPlugins", "Common Files/VST2", "Common Files/VST3", "Common Files/CLAP")}
      assert set(after.pop("plugin_dirs")) == expected
      assert before == after
      PY
      cp "$registry" repeat.toml
      ${allPaths.home.activation.yabridge.data}
      cmp repeat.toml "$registry"
      # Ordinary CLI sync discovers an installer-created directory without activation.
      later="$HOME/wine/drive_c/Program Files/Common Files/CLAP"
      mkdir -p "$later"
      cp plugin.dll "$later/Later.clap"
      ${wrappedCtl}/bin/yabridgectl sync --no-verify
      test -f .clap/yabridge/Later.clap
      mv "$later" offline
      mv "$vst/Test.dll" temporarily-removed.dll
      ${runner allPaths}/bin/yabridge-run general sync
      test -f .vst/yabridge/Test.so
      mv temporarily-removed.dll "$vst/Test.dll"
      ${allPaths.home.activation.yabridge.data}
      test -f .clap/yabridge/Later.clap
      mv offline "$later"
      mv "$vst" offline
      ${allPaths.home.activation.yabridge.data}
      test -f .vst/yabridge/Test.so
      mv offline "$vst"
      mv "$later/Later.clap" removed.clap
      ${allPaths.home.activation.yabridge.data}
      test ! -e .clap/yabridge/Later.clap
      # Never let upstream --prune inspect and remove source-side .so files.
      mkdir original
      cp plugin.dll original/Linked.dll
      echo keep > original/Native.so
      ln -s "$HOME/original" linked
      ${linked.home.activation.yabridge.data}
      test -f .vst/yabridge/Linked.so
      grep -Fx keep original/Native.so
      mv linked offline-link
      ${linked.home.activation.yabridge.data}
      ${linked.home.activation.yabridge.data}
      test -f .vst/yabridge/Linked.so
      test -L .vst/yabridge/Linked.dll
      mv offline-link linked
      ${linked.home.activation.yabridge.data}
      mv original/Linked.dll uninstalled.dll
      # Invalid prune requests must match upstream's usage error without cleanup.
      for args in "-pp" "--prune --prune" "-np --prune" "--prune --bad-option" "-n -- -p"; do
        status=0
        ${wrappedCtl}/bin/yabridgectl sync $args 2> wrapped-error || status=$?
        test "$status" = 2
        "$ctl" sync $args 2> upstream-error && exit 1
        cmp upstream-error wrapped-error
      done
      ${wrappedCtl}/bin/yabridgectl sync -nph > wrapped-help
      "$ctl" sync --help > upstream-help
      cmp upstream-help wrapped-help
      test -f .vst/yabridge/Linked.so
      ${wrappedCtl}/bin/yabridgectl sync -np
      test ! -e .vst/yabridge/Linked.so
      grep -Fx keep original/Native.so
      # A matching filename and link are insufficient without a genuine chainloader.
      ln -s "$HOME/original/Unrelated.dll" .vst/yabridge/Unrelated.dll
      ${wrappedCtl}/bin/yabridgectl sync --no-verify --prune
      grep -Fx keep .vst/yabridge/Unrelated.so
      test -L .vst/yabridge/Unrelated.dll
      grep -Fx keep original/Native.so
      # Both interactive sync modes must wait for the reconciliation lock.
      python3 - ${wrappedCtl}/bin/yabridgectl <<'PY'
      import fcntl, subprocess, sys
      for flags in (["-n"], ["-np"]):
          with open(".local/state/yabridge/managed.lock", "a") as lock:
              fcntl.flock(lock, fcntl.LOCK_EX)
              proc = subprocess.Popen([sys.argv[1], "sync", *flags])
              try:
                  proc.wait(timeout=1)
              except subprocess.TimeoutExpired:
                  pass
              else:
                  raise AssertionError(f"sync {flags} bypassed the lock")
          assert proc.wait(timeout=30) == 0
      PY
      # No implicit prefix creation. Provision even with sync and runner disabled.
      if ${single.home.activation.yabridge.data} then exit 1; fi
      test ! -e legacy
      mkdir legacy
      touch legacy/system.reg
      echo vcrun2010 > legacy/winetricks.log
      ${named.home.activation.yabridge.data}
      ${named.home.activation.yabridge.data}
      diff <(printf '%s\n' corefonts gdiplus) "Audio Prefix/winetricks.log"
      diff <(printf '%s\n' vcrun2010 corefonts) legacy/winetricks.log
      touch legacy/fail-next
      if ${single.home.activation.yabridge.data} then exit 1; fi
      ${single.home.activation.yabridge.data}
      diff <(printf '%s\n' vcrun2010 corefonts vcrun2022) legacy/winetricks.log
      # Format overrides merge named fields and independently order the rules.
      python3 - ${configured.home.file.".vst/yabridge/yabridge.toml".source} ${configured.home.file.".vst3/yabridge/yabridge.toml".source} ${settings} <<'PY'
      import sys, tomllib
      from pathlib import Path
      vst2, vst3, clap = [tomllib.loads(Path(p).read_text()) for p in sys.argv[1:]]
      assert list(vst2) == list(clap) == ["Z*", "A*", "*"]
      assert vst2["*"]["group"] == "vst2" and clap["*"]["group"] == "fallback"
      assert list(vst3) == ["Other*", "A*", "Z*", "*"]
      assert vst3["Z*"] == {"group": "first", "disable_pipes": True}
      assert vst3["A*"]["group"] == "override"
      PY

      # Scalar options and blacklist ownership apply even without sync.
      "$ctl" blacklist clear
      "$ctl" blacklist add "$HOME/manual"
      "$ctl" blacklist add "$HOME/other"
      echo '# keep this comment' >> "$registry"
      ${custom.home.activation.yabridge.data}
      cp "$registry" custom.toml
      ${custom.home.activation.yabridge.data}
      cmp custom.toml "$registry"
      grep -Fx '# keep this comment' "$registry"
      "$ctl" list
      python3 - "$registry" <<'PY'
      import sys, tomllib
      from pathlib import Path
      doc = tomllib.loads(Path(sys.argv[1]).read_text())
      assert doc["yabridge_home"] == "${standalone.programs.yabridge.package}/lib"
      assert doc["vst2_location"] == "inline" and doc["no_verify"]
      assert sorted(doc["blacklist"]) == sorted(str(Path.home()/p) for p in ["manual", "other", "original/Skip.dll", "future"])
      PY
      ${single.home.activation.yabridge.data}
      python3 - "$registry" <<'PY'
      import sys, tomllib
      from pathlib import Path
      doc = tomllib.loads(Path(sys.argv[1]).read_text())
      assert doc["vst2_location"] == "inline" and doc["no_verify"]
      assert sorted(doc["blacklist"]) == [str(Path.home()/p) for p in ["manual", "other"]]
      PY
      # Exclusive mode drops undeclared entries without claiming manual overlaps.
      ${exclusiveBlacklist.home.activation.yabridge.data}
      diff <(printf '%s\n' "$HOME/future" "$HOME/manual") <("$ctl" blacklist list)
      ${single.home.activation.yabridge.data}
      test "$("$ctl" blacklist list)" = "$HOME/manual"
      ${reset.home.activation.yabridge.data}
      python3 - "$registry" <<'PY'
      import sys, tomllib
      from pathlib import Path
      doc = tomllib.loads(Path(sys.argv[1]).read_text())
      assert "yabridge_home" not in doc and not doc["blacklist"]
      assert doc["vst2_location"] == "centralized" and not doc["no_verify"]
      PY
      cp plugin.dll "Prefix One/New Plugins/Skip.dll"
      cp plugin.dll "Prefix One/New Plugins/Include.dll"
      ${verification.home.activation.yabridge.data}
      ${runner verification}/bin/yabridge-run first sync
      test -f .vst/yabridge/Include.so
      test ! -e .vst/yabridge/Skip.so
      diff <(printf '%s\n' 'sync --verbose --force' 'sync --verbose --force') <(tail -2 sync.log)
      touch "$out"
    ''
