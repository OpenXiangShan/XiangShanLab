  class PrefetchQueueIO extends Bundle {
    class Enqueue extends PrefetchQueueEntry {
      def :=(that: SoftIPrefetchBundle): Unit = {
        this.vAddr  := PcInit(that.vaddr).signGuard
        this.source := PrefetchSource.Sw
      }
    }
    ...
    val enq: Vec[DecoupledIO[Enqueue]] = Vec(EnqueueNum, Flipped(DecoupledIO(new Enqueue)))
    val fdip: Fdip = Input(new Fdip)
    val deq: DecoupledIO[Dequeue] = DecoupledIO(new Dequeue)
    // No flush input!
  }
