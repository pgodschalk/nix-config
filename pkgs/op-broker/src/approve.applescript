on run argv
	set question to "Allow " & (item 1 of argv) & " to read from 1Password?"
	set details to "Reference: " & (item 2 of argv) & return & ¬
		"Requested by: " & (item 3 of argv)
	display dialog (question & return & return & details) ¬
		with title "1Password broker" buttons {"Deny", "Allow"} ¬
		default button "Deny" cancel button "Deny" with icon caution ¬
		giving up after 60
end run
