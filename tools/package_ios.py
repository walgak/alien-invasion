"""Package Space Warp's native launch, icon appearances, haptics host, and game.

Signing and device installation are separate steps. An unavailable icon compiler
fails before the existing destination is touched.
"""
import argparse
from pathlib import Path
import plistlib
import shutil
import tempfile

from ios_app_icons import package_icons
from ios_launch_screen import install_studio_launch


def package(args):
    root = Path(__file__).resolve().parents[1]
    for path in (args.template / 'Info.plist', args.native_host, args.pack, args.profile):
        if not path.is_file():
            raise FileNotFoundError(path)
    if args.output.resolve() == args.template.resolve():
        raise ValueError('Keep the export template separate from the delivery app')
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='space-warp-package-', dir=args.output.parent) as directory:
        app = Path(directory) / 'SpaceWarp.app'
        shutil.copytree(args.template, app)
        info = plistlib.loads((app / 'Info.plist').read_bytes())
        executable = info['CFBundleExecutable']
        shutil.copy2(args.native_host, app / executable)
        shutil.copy2(args.pack, app / (executable + '.pck'))
        shutil.copy2(args.profile, app / 'embedded.mobileprovision')
        info.update(CFBundleDisplayName='Space Warp', CFBundleName='Space Warp',
                    CFBundleVersion=args.build)
        package_icons(root, app, info)
        (app / 'Info.plist').write_bytes(plistlib.dumps(info))
        install_studio_launch(args.template, app)
        # A changed bundle must be signed again, never retain a stale signature.
        shutil.rmtree(app / '_CodeSignature', ignore_errors=True)
        if args.output.exists():
            shutil.rmtree(args.output)
        shutil.move(str(app), str(args.output))
    print(f'Packaged {args.output}; sign and verify before installing')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('template', 'native-host', 'pack', 'profile', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    parser.add_argument('--build', required=True)
    package(parser.parse_args())
