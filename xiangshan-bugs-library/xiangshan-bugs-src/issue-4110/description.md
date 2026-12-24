In previous PR #3968 added a new TL port for CMOUnit in MissQueue, but did not update the config for dcache client, which make CMOUnit and the first releaseEntry share the same sourceId. Now fix it.
