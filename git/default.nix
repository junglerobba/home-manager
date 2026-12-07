{
  pkgs,
  isMac,
  isLinux,
  ...
}:
let
  package = pkgs.git.override {
    sendEmailSupport = true;
    withLibsecret = isLinux;
  };
in
{
  programs.git = {
    enable = true;
    inherit package;

    # default in stateVersion >= 25.05
    signing.format = null;

    settings = {
      commit.verbose = true;
      pull.rebase = true;
      rebase.autostash = true;
      init.defaultBranch = "main";
      sendemail = {
        annotate = "yes";
      };
      credential.helper = if isMac then "osxkeychain" else "${package}/bin/git-credential-libsecret";
      alias = {
        ignore = "update-index --assume-unchanged";
        unignore = "update-index --no-assume-unchanged";
        ignored = "!git ls-files -v | grep ^[[:lower:]]";
      };
    };
    includes = [ { path = "~/.config/git/config.d/overrides"; } ];
  };
}
