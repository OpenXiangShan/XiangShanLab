   val isOrdered = OrderEncodings.isRequestOrder(req.bits.order)
   val block = isOrdered && waitOnReadReceipt
