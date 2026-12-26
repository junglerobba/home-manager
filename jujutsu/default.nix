{
  lib,
  pkgs,
  inputs,
  ...
}:
let
  aliases = {
    closest_bookmark = rev: "closest_bookmark(${rev})";
    tip = rev: "tip(${rev})";
  };
in
{
  programs.jujutsu = {
    enable = true;
    package = inputs.jj.packages.${pkgs.stdenv.hostPlatform.system}.default;
    settings = {
      ui = {
        default-command = "log";
        diff-formatter = [
          (lib.getExe pkgs.difftastic)
          "--width=$width"
          "--color=always"
          "$left"
          "$right"
        ];

        diff-editor = "oyui";
        diff-instructions = false;
      };

      merge-tools = {
        oyui = {
          program = "${lib.getExe pkgs.oyui}";
          edit-args = [
            "diff"
            "$left"
            "$right"
          ];
        };
      };

      git = {
        write-change-id-header = true;
        track-default-bookmark-on-clone = false;
      };
      revset-aliases = with aliases; {
        "${closest_bookmark "to"}" = "heads(::to & bookmarks())";
        "${tip "branch"}" = "heads(::branch & ~empty() & ~description(exact:\"\"))";
        "T" = "trunk()";
        "M" = "exactly(roots(reachable(@, mutable()) & (empty() | merges()) & description(exact:'')), 1)";
      };
      aliases = with aliases; {
        tug = [
          "bookmark"
          "move"
          "--from"
          (closest_bookmark "@-")
          "--to"
          (tip "@")
        ];
        nn = [
          "new"
          "--no-edit"
        ];
        l = [
          "log"
          "-r"
          "::@"
        ];
        ll = [
          "log"
          "-r"
          "::@"
          "-T"
          "builtin_log_detailed"
        ];
        sp = [
          "squash"
          "-A"
          "T"
          "-B"
          "M"
          "-i"
        ];
        rba = [
          "rebase"
          "-s"
          "roots(T..@) ~ immutable()"
          "-o"
          "T"
          "--simplify-parents"
        ];
        new-parent = [
          "squash"
          "--insert-after"
          "trunk()"
          "--insert-before"
          "M"
        ];
        reparent = [
          "rebase"
          "--insert-after"
          "trunk()"
          "--insert-before"
          "M"
          "-r"
        ];

        add-parent = [
          "rebase"
          "-s"
          "M"
          "-o"
          "M-"
          "-o"
        ];
        prune-parents = [
          "rebase"
          "-s"
          "M"
          "-o"
          "M- & mutable()"
        ];

        agit-push = [
          "util"
          "exec"
          "--"
          (lib.getExe (
            pkgs.writeShellApplication {
              name = "jj-agit-push";
              runtimeInputs = [
                pkgs.coreutils
              ];
              text = builtins.readFile ./agit-push.sh;
            }
          ))
        ];
      };
      template-aliases = {
        "commit_timestamp(commit)" = "commit.author().timestamp()";
        agit_push_topic = "change_id.short(8)";
      };
      templates = {
        draft_commit_description = ''
          concat(
            coalesce(description, "\n"),
            surround(
              "\nJJ: This commit contains the following changes:\n", "",
              indent("JJ:     ", diff.stat(72)),
            ),
            "\nJJ: ignore-rest\n",
            diff.git(),
          )
        '';
      };
    };
  };
}
