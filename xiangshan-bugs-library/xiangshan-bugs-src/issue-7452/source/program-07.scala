  def getPerm() = {
    val pm = Wire(new PtePermBundle)
    pm.d := perm.d
    pm.a := perm.a
    // V = 0 makes G a don't-care; it does not create a global mapping.
    pm.g := perm.g && perm.v
