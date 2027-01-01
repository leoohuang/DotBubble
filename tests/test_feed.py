import importlib.util
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parents[1] / "scripts" / "feed.py"
class FeedTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.temp.name)
        self.env = dict(os.environ, DOTBUBBLE_HOME=str(self.root))
    def tearDown(self):
        self.temp.cleanup()
    def run_feed(self, *args, data=None):
        return subprocess.run([sys.executable, str(SCRIPT), *args], input=data, text=True, capture_output=True, env=self.env)
    def test_roundtrip(self):
        items = [{"id":"synthetic","title":"Test","body":"A reminder","category":"Test","due":"2027-01-03T00:00:00Z"}]
        self.assertEqual(self.run_feed("replace",data=json.dumps(items)).returncode,0)
        self.assertEqual(json.loads(self.run_feed("show").stdout)["reminders"],items)
        self.assertEqual(self.root.joinpath("reminders.json").stat().st_mode & 0o777, 0o600)
    def test_invalid_input_does_not_replace_valid_feed(self):
        items=[{"id":"test","title":"Example","body":"Example"}]
        self.assertEqual(self.run_feed("replace",data=json.dumps(items)).returncode,0)
        self.assertNotEqual(self.run_feed("replace",data=json.dumps(items+items)).returncode,0)
        self.assertEqual(json.loads(self.run_feed("show").stdout)["reminders"],items)
    def test_priority_and_start(self):
        item={"id":"future","title":"Later","body":"Synthetic","priority":2,"startsAt":"2027-01-03T00:00:00Z","due":"2027-01-04T00:00:00Z"}
        self.assertEqual(self.run_feed("replace",data=json.dumps([item])).returncode,0)
        self.assertEqual(json.loads(self.run_feed("show").stdout)["reminders"],[item])
        self.assertNotEqual(self.run_feed("replace",data=json.dumps([dict(item,priority=4)])).returncode,0)
        self.assertNotEqual(self.run_feed("replace",data=json.dumps([dict(item,startsAt="2027-01-05T00:00:00Z")])).returncode,0)
    def test_sync_receipt(self):
        self.assertEqual(self.run_feed("record-sync","ok").returncode,0)
        status=json.loads((self.root/"sync-status.json").read_text())
        self.assertEqual(status["status"],"ok")
        self.assertNotEqual(self.run_feed("record-sync","invalid").returncode,0)
        self.assertEqual(json.loads((self.root/"sync-status.json").read_text()),status)
    def test_manual_isolation(self):
        manual=[{"id":"manual:local","title":"Local","body":"Private example"}]
        (self.root/"manual-reminders.json").write_text(json.dumps(manual))
        feed=[{"id":"remote","title":"Feed","body":"Example"}]
        self.assertEqual(self.run_feed("replace",data=json.dumps(feed)).returncode,0)
        self.assertEqual(json.loads(self.run_feed("show").stdout)["manual_reminders"],manual)
        self.assertNotEqual(self.run_feed("replace",data=json.dumps(manual)).returncode,0)
        self.assertEqual(json.loads(self.run_feed("show").stdout)["reminders"],feed)
    def test_requests(self):
        import uuid
        req_id=str(uuid.uuid4())
        directory=self.root/"requests"
        directory.mkdir()
        (directory/(req_id.upper()+".json")).write_text(json.dumps({"id": req_id,"reminderID":"example"}))
        self.assertEqual(len(json.loads(self.run_feed("pending-requests").stdout)),1)
        self.assertEqual(self.run_feed("ack",req_id).returncode,0)
        self.assertEqual(json.loads(self.run_feed("pending-requests").stdout),[])
        self.assertTrue((self.root/"handled"/(req_id+".json")).is_file())
        self.assertEqual(self.run_feed("ack",req_id).returncode,0)
    def test_explicit_chat_handoff(self):
        import uuid
        one,two=str(uuid.uuid4()),str(uuid.uuid4())
        directory=self.root/"requests"
        directory.mkdir()
        state={"completed":["unrelated"],"snoozed":{}}
        (self.root/"state.json").write_text(json.dumps(state))
        for rid in (one,two):
            (directory/(rid+".json")).write_text(json.dumps({"id":rid,"reminderID":"example","title":"Fictional request"}))
        # Copying a request (and a simulated chat send) does not modify the local queue.
        self.assertEqual({e["id"] for e in json.loads(self.run_feed("pending-requests").stdout)},{one,two})
        # Test fixture stands for an independently verified response to one exact request.
        self.assertEqual(self.run_feed("ack",one).returncode,0)
        self.assertEqual([e["id"] for e in json.loads(self.run_feed("pending-requests").stdout)],[two])
        self.assertEqual(self.run_feed("ack",one).returncode,0)
        self.assertEqual([e["id"] for e in json.loads(self.run_feed("pending-requests").stdout)],[two])
        self.assertEqual(json.loads((self.root/"state.json").read_text()),state)
    def test_mismatched_event_cannot_ack(self):
        import uuid
        one,two=str(uuid.uuid4()),str(uuid.uuid4())
        directory=self.root/"requests"
        directory.mkdir()
        bad=directory/(one+".json")
        bad.write_text(json.dumps({"id":two,"reminderID":"example"}))
        self.assertEqual(json.loads(self.run_feed("pending-requests").stdout),[])
        self.assertNotEqual(self.run_feed("ack",one).returncode,0)
        self.assertNotEqual(self.run_feed("ack",two).returncode,0)
        self.assertTrue(bad.exists())
if __name__=="__main__": unittest.main()
