import copy
import unittest
from unittest.mock import patch
import apple
from model import ReleaseError


class AppleBaselineTests(unittest.TestCase):
    def fixtures(self):
        builds = {'data': [], 'included': []}
        for index, groups in [(1, [apple.GROUP_ID]), (2, [])]:
            identity = str(index)
            builds['data'].append({'id': identity, 'attributes': {'version': identity, 'uploadedDate': identity},
                'relationships': {'preReleaseVersion': {'data': {'id': 'v' + identity}},
                                  'buildBetaDetail': {'data': {'id': 'b' + identity}},
                                  'betaGroups': {'data': [{'id': group} for group in groups]}}})
            builds['included'] += [{'id': 'v' + identity, 'attributes': {'version': '1.0.' + identity}},
                                   {'id': 'b' + identity, 'attributes': {'externalBuildState': 'BETA_APPROVED'}}]
        # Pinned ASC 5 computed-output contract (not the raw API's "data" envelope):
        # https://github.com/rorkai/App-Store-Connect-CLI/blob/5.0.0/internal/cli/cmdtest/versions_list_latest_test.go
        store = {'items': [{'attributes': {'versionString': '1.0.0', 'appStoreState': 'READY_FOR_SALE'},
                           'relationships': {'build': {'data': {'id': 'original'}}}}],
                 'totalCount': 1, 'hasMore': False,
                 'included': [{'id': 'original', 'type': 'builds', 'attributes': {'version': '0'}}]}
        return builds, store

    def test_store_and_testflight_have_independent_actual_builds(self):
        with patch('apple.asc', side_effect=self.fixtures()):
            state = apple.discover()
        self.assertEqual(state['ios-testflight']['buildId'], '1')
        self.assertEqual(state['ios-app-store']['buildId'], 'original')
        # A newer valid build without the external group cannot advance the baseline;
        # both valid identities remain available for exact-build promotion.
        self.assertEqual(set(state['validBuilds']), {'1', '2'})

    def test_missing_details_for_unrelated_build_do_not_block_discovery(self):
        builds, store = self.fixtures()
        del builds['data'][1]['relationships']['buildBetaDetail']
        with patch('apple.asc', side_effect=[builds, store]) as asc:
            state = apple.discover()
        self.assertEqual(state['ios-testflight']['buildId'], '1')
        self.assertEqual(state['ios-app-store']['buildId'], 'original')
        self.assertEqual(set(state['validBuilds']), {'1', '2'})
        self.assertEqual(asc.call_count, 2)

    def test_missing_included_state_is_read_from_the_exact_build(self):
        for missing in ('relationship', 'included-resource', 'external-state'):
            with self.subTest(missing=missing):
                builds, store = self.fixtures()
                if missing == 'relationship':
                    del builds['data'][0]['relationships']['buildBetaDetail']
                elif missing == 'included-resource':
                    builds['included'] = [row for row in builds['included'] if row['id'] != 'b1']
                else:
                    next(row for row in builds['included'] if row['id'] == 'b1')['attributes'].clear()
                detail = {'data': {'type': 'buildBetaDetails', 'attributes': {'externalBuildState': 'BETA_APPROVED'}}}
                with patch('apple.asc', side_effect=[builds, detail, store]) as asc:
                    state = apple.discover()
                self.assertEqual(state['ios-testflight']['buildId'], '1')
                self.assertEqual(state['ios-app-store']['buildId'], 'original')
                self.assertEqual(asc.call_args_list[1].args,
                                 ('builds', 'build-beta-detail', 'view', '--build-id', '1'))

    def test_missing_state_from_both_queries_still_blocks_discovery(self):
        builds, _ = self.fixtures()
        del builds['data'][0]['relationships']['buildBetaDetail']
        with patch('apple.asc', side_effect=[builds, {'data': None}]) as asc, \
             self.assertRaisesRegex(ReleaseError, 'missing beta distribution state'):
            apple.discover()
        self.assertEqual(asc.call_args_list[1].args, ('builds', 'build-beta-detail', 'view', '--build-id', '1'))

    def test_missing_distribution_relationship_is_unknown_not_first_release(self):
        builds, store = self.fixtures()
        del builds['data'][0]['relationships']['betaGroups']
        with patch('apple.asc', side_effect=[builds, store]), self.assertRaises(ReleaseError):
            apple.discover()

    def test_live_store_discovery_respects_asc_state_filter_families(self):
        builds, store = self.fixtures()
        def asc(*args):
            if args[:2] == ('builds', 'list'):
                return builds
            # ASC 5 rejects mixing appStoreState and appVersionState-only values
            # before sending a request. READY_FOR_SALE + --latest is its documented
            # live-version lookup, including historical versions still marked live.
            states = args[args.index('--state') + 1].split(',')
            if 'READY_FOR_SALE' in states and 'READY_FOR_DISTRIBUTION' in states:
                raise RuntimeError('ASC versions list: cannot mix state filter families')
            self.assertIn('--latest', args)
            return store
        with patch('apple.asc', side_effect=asc):
            discovered = apple.discover()
        self.assertEqual(discovered['ios-app-store']['buildId'], 'original')

    def test_confirmed_empty_latest_result_is_no_live_store_version(self):
        builds, _ = self.fixtures()
        with patch('apple.asc', side_effect=[builds, {'items': [], 'totalCount': 0, 'hasMore': False}]):
            self.assertIsNone(apple.discover()['ios-app-store'])

    def test_unknown_or_incomplete_latest_response_cannot_be_first_release(self):
        builds, store = self.fixtures()
        for result in ({}, {'items': None, 'totalCount': 0, 'hasMore': False},
                       {'items': [], 'totalCount': 1, 'hasMore': False}, store | {'hasMore': True}):
            with self.subTest(result=result), patch('apple.asc', side_effect=[builds, result]), \
                 self.assertRaisesRegex(ReleaseError, 'latest-version response'):
                apple.discover()
