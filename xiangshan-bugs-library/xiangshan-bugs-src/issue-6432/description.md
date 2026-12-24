RVV GPF mtval2 was truncated because FeedbackToLsqIO and VecMemExuOutput used GPAddrBits (50). High-GPA guest-page-faults then wrote mtval2=0. Keep the full XLEN GPA on those ports.
