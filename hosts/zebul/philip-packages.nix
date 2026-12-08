{
  # `age` is a simple file encryption tool with small explicit keys.
  # https://age-encryption.org/
  age,

  # `age-plugin-yubikey` lets `age` and `sops` use a PIV key on a YubiKey as an identity.
  # https://github.com/str4d/age-plugin-yubikey
  age-plugin-yubikey,

  # `awscli2` is the command line interface for Amazon Web Services.
  # https://aws.amazon.com/cli/
  awscli2,

  # `azure-cli` is the command line interface for Microsoft Azure.
  # https://learn.microsoft.com/en-us/cli/azure/
  azure-cli,

  # `cf` is the command line interface for the whole Cloudflare API.
  # https://developers.cloudflare.com/cf
  cf,

  # `claude` is a terminal agent for the Opus and Sonnet series of models from Anthropic.
  # https://www.claude.com/product/claude-code
  claude-code,

  # `codex` is a terminal agent for the GPT series of models from OpenAI.
  # https://openai.com/codex
  codex,

  # `colmena` deploys this flake's NixOS systems, zebul's own included.
  # https://colmena.cli.rs/
  colmena,

  # `cnc` moves files to the freedesktop Trash, and `conceal` lists, restores and empties it, as
  # trash-cli does, without gvfs.
  # https://github.com/TD-Sky/conceal
  conceal,

  # `flock-update` updates this flake's lockfile, says what that changes on each host, and switches
  # them all to it (packages/flock-update).
  flock-update,

  # `ghostty` is a terminal emulator from Mitchell Hashimoto.
  # https://ghostty.org/
  ghostty,

  # `ghostty-layout` opens a Ghostty window of tabs of split panes, each a zmx session on a remote
  # host (packages/ghostty-layout). The layouts, and their launcher entries, are in ~/.config and
  # ~/.local/share/applications.
  ghostty-layout,

  # `chromium` is a browser from Google.
  # https://www.chromium.org/
  chromium,

  # `gh` is the command line GitHub client.
  # https://cli.github.com/
  gh,

  # `google-cloud-sdk` is the command line interface for Google Cloud Platform.
  # https://cloud.google.com/sdk/
  google-cloud-sdk,

  # `kubectl` is the command line interface for Kubernetes clusters.
  # https://kubernetes.io/docs/reference/kubectl/
  kubectl,

  # `kubectl oidc-login` is a kubectl plugin for OpenID Connect authentication.
  # https://github.com/int128/kubelogin
  kubelogin-oidc,

  # `secret-tool` (from libsecret) stores and retrieves passwords in the Secret Service from the CLI.
  # https://gnome.pages.gitlab.gnome.org/libsecret/
  libsecret,

  # `oci-cli` is the command line interface for Oracle Cloud Infrastructure.
  # https://docs.oracle.com/en-us/iaas/Content/API/Concepts/cliconcepts.htm
  oci-cli,

  # `signal` is the Signal secure messaging client.
  # https://signal.org/
  signal-desktop,

  # Slack is the Searchable Log of All Conversation and Knowledge.
  # https://slack.com/
  slack,

  # `sound-test` plays "front left" and "front right" and listens for them on the webcam
  # (packages/sound-test).
  sound-test,

  # `sops` edits structured files whose values are encrypted, here with `age` recipients.
  # https://getsops.io/
  sops,

  # `terraform` is an infrastructure as code tool by HashiCorp.
  # https://www.terraform.io/
  terraform,

  # `wl-copy` and `wl-paste` (from wl-clipboard) copy to and paste from the Wayland clipboard.
  # Claude Code runs `wl-paste` to paste images.
  # https://github.com/bugaevc/wl-clipboard
  wl-clipboard,

  # Zoom is a cloud-based video communications platform that enables virtual meetings, webinars,
  # messaging, and collaboration across devices.
  # https://zoom.us/
  zoom-us,
}@args:

builtins.attrValues args
