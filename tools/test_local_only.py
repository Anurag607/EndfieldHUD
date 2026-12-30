#!/usr/bin/env python3
"""Focused regression tests for the local-only boundary, without launching HUD."""
import unittest
from check_local_only import FORBIDDEN


class NetworkBoundaryTests(unittest.TestCase):
    def test_outbound_apis_are_detected(self):
        for call in ('URLSession(configuration: config)', 'session.dataTask(with: request)',
                     'WinHttpOpen(L"agent", 0)', 'WinHttpSendRequest(handle)',
                     'WKWebView(frame: bounds)', 'socket(AF_INET, SOCK_STREAM, 0)',
                     'CreateCoreWebView2EnvironmentWithOptions(nullptr)'):
            with self.subTest(call=call):
                self.assertIsNotNone(FORBIDDEN.search(call))

    def test_local_compatibility_interfaces_are_allowed(self):
        for call in ('WinHttpAccountTransport::start(request, done)',
                     'controller.connect(region: .global)', 'editor.connect(host)',
                     'store.load(file)', 'transport.post(callback)'):
            with self.subTest(call=call):
                self.assertIsNone(FORBIDDEN.search(call))


if __name__ == '__main__':
    unittest.main()
