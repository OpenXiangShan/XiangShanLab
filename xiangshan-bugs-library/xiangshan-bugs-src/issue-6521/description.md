NC loads re-enter LoadUnit with data and bus exceptions from LoadQueueUncache. Normal pipeline exception updates can overwrite these completed access results.

Preserve incoming exceptions for nc_with_data in S1-S3, including loadAccessFault and hardwareError. Apply this before S2 replay and wakeup decisions so failed NC accesses take the exception writeback path.
