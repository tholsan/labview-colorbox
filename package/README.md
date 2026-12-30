# VIPM package

The package holds the library, Microsoft's files, the examples, a palette under Addons and the license. Tests and the DLL's source are left out.

## Build

Run `powershell -ExecutionPolicy Bypass -File build.ps1`. Do not build `Color Picker Popup.vipb` directly in VIPM: the script first collects the files
in `..\builds\stage`. Then it lets VIPM build, and checks the package. The package ends up in `..\builds\`, which is not in git.

Needs:

- LabVIEW 2024 64-bit, or another version from 2023 with `-LabVIEW`. The package can still be installed in LabVIEW 2020 and later.
- VIPM Pro, or Community, which is for non-commercial work in a public repository. Activate it in the VIPM program. Only setting
  `VIPM_COMMUNITY_EDITION` for the command line is not enough.
- "Use Save Version when Building Packages" turned on in VIPM's options. Without it, `build.ps1 -For2024` makes a package for LabVIEW 2024 and later.
- LabVIEW 2024 not running. VIs left in its memory give the error "cross-linked".

Raise `Library_Version` in the `.vipb` for each release.

The package was called LabVIEW ColorBox (`tholsan_lib_labview_colorbox`) up to 0.6.0.1. VIPM sees Color Picker Popup as another package, so uninstall the old one first.

## Why there is a post-install VI

The package holds two `WebView2Loader.dll`, for 32 and 64 bits, and one VI that links to each. VIPM saves all VIs in 64-bit LabVIEW, which
cannot load the 32-bit file and points `Link WebView2 Loader x86.vi` to the 64-bit one. No exe could then be built in 32-bit LabVIEW.
`build.ps1` therefore adds an untouched copy, `Link WebView2 Loader x86.original`, and `Post-Install.vi` puts it in place when the package is
installed in 32-bit LabVIEW. It does nothing in 64-bit LabVIEW. The folder name of the package is
written in that VI: change it there too if the package gets another name, or it cannot be installed in 32-bit LabVIEW. So always build in 64-bit LabVIEW, as the script does.

These did not help: changing the order or names of the two VIs, and making the links active only while an exe is built. VIPM refuses a package that
was changed after the build.

## Test a new package

1. Install it in 32 and 64-bit LabVIEW: `vipm install <file> --labview-version 2025 --labview-bitness 32`. With Community the file must lie in the repository.
2. The six VIs are on the palette. Restart LabVIEW, open the installed `Color Picker Simple Example.vi` and `Color Picker Example.vi` without any project, and open the picker. In the
   development project LabVIEW has already loaded Microsoft's files, which can hide a mistake.
3. Build an exe from an unrelated project in both. `data\WebView2Loader.dll` should be 195,440 bytes in 64-bit and 155,504 in 32-bit, and the exe opens the picker.

LabVIEW keeps the DLLs in use once the picker has been opened. Uninstalling with LabVIEW open therefore leaves them in `vi.lib\tholsan`, and installing
over them failed with error 8, "Try running as admin". The package now makes VIPM close LabVIEW before it installs (`close_labview_before_install`), and
the files are then replaced.
