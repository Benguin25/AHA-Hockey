Online play. Nothing in here touches nodes, and the sim does not know it exists.

| File | Job |
|---|---|
| `transport.gd` | The interface: host, join, send, receive, close. `enet_transport.gd` is the real one, `loop_transport.gd` is for tests, `bad_net.gd` wraps either to fake a bad connection |
| `link.gd` | Hello, ready, pause, goodbye. `host_link.gd` and `join_link.gd` add each side's half of the match |
| `input_frame.gd`, `press_reader.gd` | The friend's keys, with lost presses recovered |
| `snapshot.gd`, `event_mail.gd`, `packet.gd` | What the host sends, and the bytes |
| `playback.gd`, `forecast.gd` | The friend's view of a moment ago, and his guess of right now |
| `side.gd` | Turns the rink round for a friend on the other team |
| `line_quality.gd` | Whether the connection is good, unstable or bad |
| `invite.gd`, `port_opener.gd` | The invite text and the friend code (the friend's router opens instead, and the host calls him), and asking the router for an open port |
