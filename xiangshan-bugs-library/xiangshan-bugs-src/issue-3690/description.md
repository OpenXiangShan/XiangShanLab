We now have support for the Vstart first only fault trigger for vector access.
Dependency merging of anomalous old data is performed by the backend. But don't remove anomalous old data dependency merging in VLSU for now.

Timing has been evaluated and theoretically no new critical paths will be introduced. It will introduce a slight area increase.
