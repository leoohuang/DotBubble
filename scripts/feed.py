#!/usr/bin/env python3
"""Local-only adapter for agents. Replace feed atomically, read pending help requests."""
import argparse, datetime, json, os, pathlib, sys, tempfile, uuid
ROOT = pathlib.Path(os.environ.get("DOTBUBBLE_HOME", str(pathlib.Path.home() / "Library/Application Support/DotBubble")))
def dump(path, value):
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=".tmp-")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(value, f, ensure_ascii=False, indent=2)
            f.write("\n")
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp): os.unlink(tmp)
def read(path, default):
    try: return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError: return default
def validate(items):
    if not isinstance(items, list): raise ValueError("Expected an array")
    ids=set()
    for item in items:
        if not isinstance(item, dict): raise ValueError("Expected an object")
        for key in ("id","title","body"):
            if not isinstance(item.get(key),str) or not item[key].strip(): raise ValueError("Missing "+key)
        if item["id"].startswith("manual:"): raise ValueError("Reserved manual ID namespace")
        if item["id"] in ids: raise ValueError("Duplicate ID")
        ids.add(item["id"])
        for key in ("category","url","source"):
            if key in item and item[key] is not None and not isinstance(item[key],str): raise ValueError("Invalid "+key)
        for key in ("due", "startsAt"):
            if key in item and item[key] is not None:
                datetime.datetime.strptime(item[key], "%Y-%m-%dT%H:%M:%SZ")
        if item.get("priority") is not None and (type(item["priority"]) is not int or item["priority"] not in (0,1,2)):
            raise ValueError("Invalid priority")
        if item.get("due") and item.get("startsAt") and item["startsAt"] > item["due"]:
            raise ValueError("startsAt is later than due")
    return items
def verified_request(path, expected_id):
    event = read(path, {})
    if not isinstance(event, dict) or not isinstance(event.get("id"), str):
        raise ValueError("Invalid request record")
    if str(uuid.UUID(event["id"])) != expected_id:
        raise ValueError("Request ID does not match filename")
    if not isinstance(event.get("reminderID"), str) or not event["reminderID"].strip():
        raise ValueError("Invalid reminder ID")
    return event

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("command",choices=["replace","show","pending-requests","ack","record-sync"])
    parser.add_argument("id",nargs="?")
    args=parser.parse_args()
    if args.command=="replace":
        items=validate(json.load(sys.stdin)); dump(ROOT/"reminders.json",items); print(f"Saved {len(items)} reminders")
    elif args.command=="show":
        result={"reminders":read(ROOT/"reminders.json",[]),"state":read(ROOT/"state.json",{})}
        try: result["manual_reminders"]=read(ROOT/"manual-reminders.json",[])
        except (OSError,ValueError): result["manual_reminders"]=[]; result["manual_error"]=True
        print(json.dumps(result,ensure_ascii=False,indent=2))
    elif args.command=="record-sync":
        if args.id not in ("ok","error"): raise ValueError("Expected ok or error")
        checked=datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        dump(ROOT/"sync-status.json",{"checkedAt":checked,"status":args.id})
    elif args.command=="pending-requests":
        pending=[]
        for path in sorted((ROOT/"requests").glob("*.json")):
            try:
                event=verified_request(path,str(uuid.UUID(path.stem)))
                pending.append(event)
            except (OSError,ValueError): print("Skipped unreadable local request; retained original file.",file=sys.stderr)
        print(json.dumps(pending,ensure_ascii=False,indent=2))
    elif args.command=="ack":
        name=str(uuid.UUID(args.id))
        # Legacy Swift generated uppercase UUID names. Accept exact UUID equivalence on any filesystem.
        candidates=[p for p in (ROOT/"requests").glob("*.json") if p.stem.lower()==name]
        dst=ROOT/"handled"/(name+".json")
        dst.parent.mkdir(parents=True,exist_ok=True,mode=0o700)
        if not candidates:
            handled=[p for p in dst.parent.glob("*.json") if p.stem.lower()==name]
            if len(handled)==1:
                verified_request(handled[0],name)
                return
            if handled: raise ValueError("Ambiguous handled request ID")
            raise FileNotFoundError("No matching pending request")
        if len(candidates)!=1: raise ValueError("Ambiguous duplicate request ID")
        src=candidates[0]
        if any(p.stem.lower()==name for p in dst.parent.glob("*.json")): raise ValueError("Request already acknowledged with a pending duplicate")
        verified_request(src,name)
        os.replace(src,dst)
if __name__=="__main__": main()
