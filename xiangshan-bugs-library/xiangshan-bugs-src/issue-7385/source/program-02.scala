override protected def illegalValueBehavior: Option[String] =
  Some(s"Other writes are legalized to ${Disabled.litValue}=disabled.")
