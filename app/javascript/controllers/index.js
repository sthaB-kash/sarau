// Controllers load only when an element using them appears on the page, so a
// phone does not download map or upload code on pages that do not need it.
import { application } from "controllers/application"
import { lazyLoadControllersFrom } from "@hotwired/stimulus-loading"
lazyLoadControllersFrom("controllers", application)
