"""Run with the packaged Python inside mini's sandbox, without a live model."""
import socket
import stat
import tempfile
import unittest
from pathlib import Path


class MiniRuntime(unittest.TestCase):
    def test_manifest(self):
        import tools.results as results
        body = results.ARCHIVE_LIST_HEADING + ''.join(
            f'\n- ~/.hermes/cache/pruned/item_{n:04}.txt' for n in range(173))
        original = 'decision\n\n' + body + '\n\nrecent turn'
        with tempfile.TemporaryDirectory() as root:
            view = results.mini_archive_view(original, Path(root))
            self.assertLess(len(view), 300)
            self.assertTrue(view.startswith('decision'))
            self.assertTrue(view.endswith('recent turn'))
            self.assertEqual(view, results.mini_archive_view(original, Path(root)))
            manifest, = Path(root).glob('*.txt')
            self.assertIn(str(manifest), view)
            self.assertEqual(manifest.read_text().strip(), body)
            self.assertEqual(results.mini_archive_view(original, manifest), original)
            self.assertEqual(results.mini_archive_view('short', Path(root)), 'short')

    def test_kernel(self):
        import tools.code_kernel as kernel

        with tempfile.TemporaryDirectory() as root:
            k = kernel.SessionKernel(('probe',))
            k.tmpdir = root
            try:
                endpoint = Path(kernel._bind_rpc_socket(k))
                self.assertEqual(endpoint.parent, Path(root))
                self.assertEqual(stat.S_IMODE(endpoint.stat().st_mode), 0o600)
                with socket.socket(socket.AF_UNIX) as client:
                    client.settimeout(2)
                    client.connect(str(endpoint))
                    with k.server_sock.accept()[0] as peer:
                        client.sendall(b'probe')
                        self.assertEqual(peer.recv(5), b'probe')
            finally:
                if k.server_sock:
                    k.server_sock.close()


if __name__ == '__main__':
    unittest.main()
