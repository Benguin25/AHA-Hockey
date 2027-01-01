class_name FairWait
extends RefCounted
## Fair online: holds the host's own keys back for as long as his friends' take to reach
## him. It reads them the way a friend's are read, so no press is lost when the wait changes.

## Ticks.
var wait: int = 0
var _waiting: Array[InputFrame] = []
var _newest := InputFrame.new()
var _now := InputFrame.new()
var _reader := PressReader.new()


## What he presses now goes in, and what he pressed a little while ago comes out.
func take(input: SkaterInput, switched: bool) -> PressReader.Order:
	_newest = InputFrame.take(input, switched, _newest)
	_waiting.append(_newest)
	while _waiting.size() > wait:
		_now = _waiting.pop_front()
	return _reader.read(_now)


static func ticks_for(ping: float, tuning: NetTuning) -> int:
	return clampi(roundi(ping * tuning.fair_share * MatchSim.TICKS_PER_SECOND / 1000.0), 0, int(tuning.fair_most))
