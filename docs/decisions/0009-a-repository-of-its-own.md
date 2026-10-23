# 0009 - A repository of its own

Writing Battle Pass was built in a `writer/` folder on a branch of
KallumS/DAW-Battle-Pass, because that was the repository the session could
reach. The user then asked to keep it separate. A branch was considered and
turned down: it would always carry a copy of DAW Battle Pass, its downloads
would hang off a side branch, and the two products' docs would stay
tangled. Like Miderator and Noterator, it gets its own repository.

`git subtree split --prefix=writer` carried the app's own history across
(every commit that touched it, with the app at the top level). The build,
the licence (GPL-3.0, as DAW Battle Pass), and the docs written for it were
added here; its decisions were renumbered from DAW Battle Pass's 0018-0025
to 0001-0008. DAW Battle Pass's branch then had every trace of it removed.

The ideas it shares with DAW Battle Pass - the time passed in, active time
only, tiers for time and levels for actions, rewards from seeds, nothing
earned lost - keep their records there; [`../ARCHITECTURE.md`](../ARCHITECTURE.md)
links to them.
