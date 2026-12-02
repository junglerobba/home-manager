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
    jira_ticket_id = description: "jira_ticket_id(${description})";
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
      };
      template-aliases = {
        "commit_timestamp(commit)" = "commit.author().timestamp()";
        "subject_ticket_id" = ''
          self.description().match(regex:"^\\b[A-Z][A-Z0-9_]+-[1-9][0-9]*")
        '';
        "trailer_ticket_id" = ''
          self.trailers().filter(|t| t.key() == "Ticket")
        '';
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
        git_push_bookmark = ''
          coalesce(
            if(
              trailer_ticket_id.len() == 1,
              concat(
                "feature/",
                trailer_ticket_id.first().value()
              )
            ),
            if(
              subject_ticket_id.len() > 0,
              concat(
                "feature/",
                subject_ticket_id
              )
            ),
            concat(
              "push-",
              change_id.short()
            )
          )
        '';
      };
    };
  };
}
