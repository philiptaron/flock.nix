# Booting zebul from a UKI

A trial on 2026-12-26. A unified kernel image (UKI) is one EFI program that holds the kernel, the initrd and
the command line, behind a small loader from systemd (the stub). zebul's firmware started one directly, with
no boot loader, and the system came up as usual.

zebul stays on Limine with its menu. The UKI wasn't faster, and nothing here uses what it adds yet. It's worth
another look together with Secure Boot signing.

## What it cost

By the firmware's own clock (`/sys/firmware/acpi/fpdt/boot/`), one boot each:

| | Limine | UKI |
|---|---|---|
| Loading the boot program | 0.01 s | 0.51 s |
| From its start until the kernel takes over | 1.36 s | 1.07 s |
| Together | 1.37 s | 1.58 s |

Limine's time has its menu in it, which is shown for 1 s. Without that it would be about 0.4 s.

The UKI was 116 MB: 84 MB of initrd, most of the rest the kernel. What takes the time wasn't measured apart,
but it's probably the hashing. The firmware measures the whole file into the TPM as it loads it, the stub
measures each part, and the kernel inside is measured once more when it's started. The TPM has SHA-256 and
SHA-384 turned on, so each of those is done twice. Reading the file is little of it: Limine reads as much in
under 0.2 s.

So to make it faster:

- Make it smaller. The time should go with the size.
- Turn one of the TPM's two hashes off in the firmware setup.

## What it would add

- One file to sign, so that Secure Boot covers the initrd and the command line too. The firmware needs keys of
  our own for that, and has to refuse what isn't signed. Today it starts unsigned programs.
- Measurements of the system in the TPM's PCR 11, which a disk's key can be bound to.

## Making one

nixpkgs has `boot.uki` and `system.build.uki`, but nothing that installs one for each generation. The command
line has the path of the system in it, so a system can't contain its own UKI: it has to be made when the
system is installed. That takes half a second.

```bash
top=$(readlink -f /nix/var/nix/profiles/system)
echo -n "init=$top/init $(cat $top/kernel-params) video=efifb:3840x1600" > cmdline
$(nix build --no-link --print-out-paths .#nixosConfigurations.zebul.pkgs.systemdUkify^out)/lib/systemd/ukify build \
  --linux=$top/kernel --initrd=$top/initrd --cmdline=@cmdline --os-release=@$top/etc/os-release \
  --stub=$top/systemd/lib/systemd/boot/efi/linuxx64.efi.stub --output=zebul.efi
```

`video=efifb:3840x1600` has the kernel set the screen's resolution, which Limine does otherwise.
`root=gpt-auto` works, because the stub tells systemd which disk it came from, as Limine does.

## Trying one

`efibootmgr --create-only` makes a boot entry without putting it in the boot order, and `--bootnext` has the
firmware start it once. If that fails, the next start is Limine again.

```bash
cp zebul.efi /boot/EFI/Linux/zebul-trial.efi
efibootmgr --create-only --disk /dev/nvme3n1 --part 1 --label 'zebul UKI trial' --loader '\EFI\Linux\zebul-trial.efi'
efibootmgr --bootnext 0000   # the number it got
```

Check which disk `/boot` is on first: the numbers of the NVMe disks can change.

## If it's done for good

- Have the firmware start the newest generation's UKI, and keep Limine as the second boot entry, with its
  older generations and its editor. The firmware's F11 menu gets there.
- A UKI's command line can't be edited at boot when Secure Boot is on, so Limine's editor, or a second UKI for
  rescue, has to be the way in when sudo doesn't work.
- `/boot` holds 1.9 GB. A UKI shares nothing with Limine's copies of the same kernel and initrd.
