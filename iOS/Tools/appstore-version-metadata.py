#!/usr/bin/env python3
"""Preview or apply Sonance's version-specific iOS listing text to an exact ASC version.

Does not change shared app info, privacy labels, age ratings, screenshots, or review
status. Requires the existing AppFleet ASC client and its configured API environment.
"""
import argparse
import importlib.util
import json
from pathlib import Path
import re
import sys

EDITABLE = {'PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY'}
FIELDS = {'description': 'description', 'keywords': 'keywords', 'promotional_text': 'promotionalText',
          'support_url': 'supportUrl', 'marketing_url': 'marketingUrl'}


def items(response):
    data = response.get('data')
    if not isinstance(data, list) or response.get('links', {}).get('next'):
        raise ValueError('Apple collection is malformed or paginated; inspect it manually')
    return data


def resource_id(value):
    if not re.fullmatch(r'[A-Za-z0-9_-]{1,200}', value):
        raise ValueError('Invalid Apple resource identifier')
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app-id', required=True, type=resource_id)
    parser.add_argument('--version-id', required=True, type=resource_id)
    parser.add_argument('--bundle-id', required=True)
    parser.add_argument('--version', required=True)
    parser.add_argument('--metadata', type=Path, default=Path(__file__).resolve().parents[1] / 'appstore-metadata.json')
    parser.add_argument('--asc-dir', type=Path, default=Path.home() / 'Documents/Software/AppFleet/asc')
    parser.add_argument('--apply', action='store_true', help='Apply version-localized fields after identity and state checks')
    args = parser.parse_args()
    meta = json.loads(args.metadata.read_text())
    desired = {dst: meta[src] for src, dst in FIELDS.items()}
    locale = meta['locale']
    if locale != 'en-US' or any(not isinstance(v, str) or not v.strip() for v in desired.values()):
        raise ValueError('Invalid locale or empty listing field')
    for field, limit in [('description', 4000), ('keywords', 100), ('promotionalText', 170)]:
        if len(desired[field]) > limit:
            raise ValueError(f'{field} exceeds {limit} characters')

    sys.path.insert(0, str(args.asc_dir))
    spec = importlib.util.spec_from_file_location('sonance_asc_api', args.asc_dir / 'api.py')
    if not spec or not spec.loader: raise RuntimeError('AppFleet ASC client unavailable')
    module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
    api = module.api
    app = api('GET', f'/v1/apps/{args.app_id}')['data']
    if app.get('id') != args.app_id or app.get('attributes', {}).get('bundleId') != args.bundle_id:
        raise ValueError('App or bundle ID mismatch')
    versions = items(api('GET', f'/v1/apps/{args.app_id}/appStoreVersions?limit=50'))
    target = next((v for v in versions if v.get('id') == args.version_id), None)
    attrs = (target or {}).get('attributes', {})
    if attrs.get('platform') != 'IOS' or attrs.get('versionString') != args.version:
        raise ValueError('Exact version does not belong to this app as the requested iOS version')
    if attrs.get('appStoreState') not in EDITABLE:
        raise ValueError(f"iOS version is not editable: {attrs.get('appStoreState')}")
    locs = items(api('GET', f'/v1/appStoreVersions/{args.version_id}/appStoreVersionLocalizations?limit=50'))
    matches = [v for v in locs if v.get('attributes', {}).get('locale') == locale]
    if len(matches) > 1: raise ValueError('Multiple localizations match the requested locale')
    loc = matches[0] if matches else None
    before = loc.get('attributes', {}) if loc else {}
    delta = {k: v for k, v in desired.items() if before.get(k) != v}
    print(f"Exact app {args.app_id}, iOS version {args.version} ({args.version_id}), {locale}: {', '.join(delta) or 'no changes'}")
    if not args.apply:
        print('Preview only. Shared app info, privacy, screenshots, review notes and submission are not changed.')
        return
    # Re-read the version immediately before any write to avoid applying after a state change.
    fresh = api('GET', f'/v1/appStoreVersions/{args.version_id}')['data'].get('attributes', {})
    if fresh.get('platform') != 'IOS' or fresh.get('versionString') != args.version or fresh.get('appStoreState') not in EDITABLE:
        raise ValueError('Version changed after preview; no metadata was sent')
    if delta and loc:
        lid = resource_id(loc['id'])
        api('PATCH', f'/v1/appStoreVersionLocalizations/{lid}', {'data': {'type': 'appStoreVersionLocalizations', 'id': lid, 'attributes': delta}})
    elif delta:
        api('POST', '/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations',
            'attributes': {'locale': locale, **desired}, 'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': args.version_id}}}}})
    verified = items(api('GET', f'/v1/appStoreVersions/{args.version_id}/appStoreVersionLocalizations?limit=50'))
    match = next((v for v in verified if v.get('attributes', {}).get('locale') == locale), None)
    if not match or any(match['attributes'].get(k) != v for k, v in desired.items()):
        raise RuntimeError('Apple read-back did not match; inspect remote state before retrying')
    print('iOS version text verified by Apple read-back. Other listing requirements remain separate.')


if __name__ == '__main__':
    try: main()
    except (OSError, KeyError, ValueError, RuntimeError) as error:
        print(f'Error: {error}', file=sys.stderr); sys.exit(1)
