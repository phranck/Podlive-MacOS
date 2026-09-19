#!/usr/bin/env python3
"""Listens to the Parse LiveQuery socket the app subscribes to, and prints every event.

Exists because the app cannot say whether the server is sending: its own log names the connection and
the subscription and nothing after them. Run it whilst a podcast is broadcasting, when a listener count
moves on its own every few seconds, and silence is then an answer rather than an absence of news.

    python3 -m venv /tmp/ws-venv && /tmp/ws-venv/bin/pip install websockets
    /tmp/ws-venv/bin/python Scripts/livequery-probe.py 300
"""

import asyncio, json, plistlib, sys, datetime, websockets

BACKEND = 0 if (len(sys.argv) > 2 and sys.argv[2] == "staging") else 1
entry = plistlib.load(open("App/Podlive/Supporting Files/Parse.plist","rb"))[BACKEND]
url = entry["ParseServerUrl"].replace("https://", "wss://").replace("http://", "ws://")
seconds = int(sys.argv[1]) if len(sys.argv) > 1 else 45

def stamp(): return datetime.datetime.now().strftime("%H:%M:%S")

async def main():
    print(f"{stamp()}  verbinde mit {url}")
    async with websockets.connect(url) as ws:
        await ws.send(json.dumps({"op":"connect","applicationId":entry["ParseApplicationId"],"clientKey":entry["ParseClientKey"]}))
        await ws.send(json.dumps({"op":"subscribe","requestId":1,"query":{"className":"Channel","where":{"isEnabled":True}}}))
        events = 0
        try:
            while True:
                raw = await asyncio.wait_for(ws.recv(), timeout=seconds)
                msg = json.loads(raw)
                op = msg.get("op")
                if op in ("connected","subscribed"):
                    print(f"{stamp()}  {op}")
                elif op == "error":
                    print(f"{stamp()}  FEHLER {msg.get('code')}: {msg.get('error')}")
                else:
                    events += 1
                    o = msg.get("object", {})
                    print(f"{stamp()}  {op}  {o.get('name')}  state={o.get('state')} listener={o.get('listenerCount')}")
        except asyncio.TimeoutError:
            print(f"{stamp()}  {seconds}s ohne weitere Nachricht, {events} Events insgesamt")

asyncio.run(main())
