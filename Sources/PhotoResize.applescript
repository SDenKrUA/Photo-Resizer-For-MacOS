property defaultsDomain : "app.photoresize.PhotoResize"

on run
	my showSettings()
end run

on open droppedItems
	set appLanguage to my currentLanguage()
	set targetSize to my chooseTargetSize(appLanguage)
	if targetSize is missing value then return
	set jpegQuality to my chooseJpegQuality(appLanguage)
	if jpegQuality is missing value then return
	
	set scriptPath to POSIX path of ((path to me as text) & "Contents:Resources:resize.sh")
	set appFolderPath to POSIX path of ((path to me as text) & "::")
	set listPath to do shell script "/usr/bin/mktemp /tmp/photoresize-items.XXXXXX"
	
	set dropCount to count of droppedItems
	set itemsToProcess to droppedItems
	set finderItems to my finderSelection()
	if (count of finderItems) is greater than dropCount then
		set itemsToProcess to finderItems
	end if
	
	repeat with droppedItem in itemsToProcess
		set itemPath to POSIX path of droppedItem
		do shell script "/usr/bin/printf '%s\\n' " & quoted form of itemPath & " >> " & quoted form of listPath
	end repeat
	
	set commandText to quoted form of scriptPath & " " & quoted form of (targetSize as text) & " --quality " & quoted form of (jpegQuality as text) & " --language " & quoted form of appLanguage & " --output-root " & quoted form of appFolderPath & " --list " & quoted form of listPath
	
	try
		set reportText to do shell script commandText
		do shell script "/bin/rm -f " & quoted form of listPath
		display dialog reportText buttons {my txt("ok", appLanguage)} default button (my txt("ok", appLanguage)) with title (my txt("doneTitle", appLanguage))
	on error errorMessage
		do shell script "/bin/rm -f " & quoted form of listPath
		display dialog errorMessage buttons {my txt("ok", appLanguage)} default button (my txt("ok", appLanguage)) with icon caution with title (my txt("errorTitle", appLanguage))
	end try
end open

on showSettings()
	set appLanguage to my currentLanguage()
	repeat
		set pickedList to choose from list {my txt("settingsLanguage", appLanguage), my txt("settingsSize", appLanguage), my txt("settingsQuality", appLanguage), my txt("settingsReset", appLanguage), my txt("settingsDone", appLanguage)} with title (my txt("settingsTitle", appLanguage)) with prompt (my settingsSummary(appLanguage)) OK button name (my txt("ok", appLanguage)) cancel button name (my txt("settingsDone", appLanguage))
		if pickedList is false then exit repeat
		set picked to item 1 of pickedList
		
		if picked is my txt("settingsLanguage", appLanguage) then
			set appLanguage to my chooseLanguage(appLanguage)
		else if picked is my txt("settingsSize", appLanguage) then
			my chooseDefaultSize(appLanguage)
		else if picked is my txt("settingsQuality", appLanguage) then
			my chooseDefaultQuality(appLanguage)
		else if picked is my txt("settingsReset", appLanguage) then
			my resetSettings(appLanguage)
		else
			exit repeat
		end if
		set appLanguage to my currentLanguage()
	end repeat
end showSettings

on chooseLanguage(appLanguage)
	set currentValue to my currentLanguage()
	if currentValue is "en" then
		set defaultItem to "English"
	else
		set defaultItem to "Українська"
	end if
	
	set pickedList to choose from list {"Українська", "English"} with title (my txt("settingsTitle", appLanguage)) with prompt (my txt("chooseLanguage", appLanguage)) default items {defaultItem} OK button name (my txt("ok", appLanguage)) cancel button name (my txt("cancel", appLanguage))
	if pickedList is false then return currentValue
	
	set picked to item 1 of pickedList
	if picked is "English" then
		my writeDefault("language", "en")
		return "en"
	else
		my writeDefault("language", "uk")
		return "uk"
	end if
end chooseLanguage

on chooseDefaultSize(appLanguage)
	set sizeValue to my currentDefaultSize()
	set defaultItem to my defaultSizeListItem(sizeValue, appLanguage)
	set pickedList to choose from list {"640", "1024", "1280", "1920", my txt("customSize", appLanguage)} with title (my txt("settingsTitle", appLanguage)) with prompt (my txt("chooseDefaultSize", appLanguage)) default items {defaultItem} OK button name (my txt("ok", appLanguage)) cancel button name (my txt("cancel", appLanguage))
	if pickedList is false then return
	
	set picked to item 1 of pickedList
	if picked is my txt("customSize", appLanguage) then
		set customSize to text returned of (display dialog (my txt("enterSize", appLanguage)) default answer (sizeValue as text) buttons {my txt("ok", appLanguage), my txt("cancel", appLanguage)} default button (my txt("ok", appLanguage)) cancel button (my txt("cancel", appLanguage)) with title (my txt("customSize", appLanguage)))
		set numericSize to my validPositiveInteger(customSize, appLanguage)
		if numericSize is not missing value then my writeDefault("defaultSize", numericSize as text)
	else
		my writeDefault("defaultSize", picked)
	end if
end chooseDefaultSize

on chooseDefaultQuality(appLanguage)
	set qualityValue to my currentDefaultQuality()
	set pickedList to choose from list {"30", "40", "50", "60", "70", "80", "90", "100"} with title (my txt("settingsTitle", appLanguage)) with prompt (my txt("chooseDefaultQuality", appLanguage)) default items {(qualityValue as text)} OK button name (my txt("ok", appLanguage)) cancel button name (my txt("cancel", appLanguage))
	if pickedList is false then return
	my writeDefault("defaultQuality", item 1 of pickedList)
end chooseDefaultQuality

on resetSettings(appLanguage)
	set answer to button returned of (display dialog (my txt("resetConfirm", appLanguage)) buttons {my txt("cancel", appLanguage), my txt("reset", appLanguage)} default button (my txt("cancel", appLanguage)) cancel button (my txt("cancel", appLanguage)) with title (my txt("settingsTitle", appLanguage)))
	if answer is my txt("reset", appLanguage) then
		do shell script "/usr/bin/defaults delete " & defaultsDomain & " 2>/dev/null || true"
	end if
end resetSettings

on chooseTargetSize(appLanguage)
	set sizeValue to my currentDefaultSize()
	set defaultItem to my defaultSizeListItem(sizeValue, appLanguage)
	set pickedList to choose from list {"640", "1024", "1280", "1920", my txt("customSize", appLanguage)} with title "PhotoResize" with prompt (my txt("chooseSize", appLanguage)) default items {defaultItem} OK button name (my txt("ok", appLanguage)) cancel button name (my txt("cancel", appLanguage))
	if pickedList is false then return missing value
	set picked to item 1 of pickedList
	
	if picked is my txt("customSize", appLanguage) then
		set customSize to text returned of (display dialog (my txt("enterSize", appLanguage)) default answer (sizeValue as text) buttons {my txt("ok", appLanguage), my txt("cancel", appLanguage)} default button (my txt("ok", appLanguage)) cancel button (my txt("cancel", appLanguage)) with title (my txt("customSize", appLanguage)))
		return my validPositiveInteger(customSize, appLanguage)
	end if
	
	return picked as integer
end chooseTargetSize

on chooseJpegQuality(appLanguage)
	set qualityValue to my currentDefaultQuality()
	set pickedList to choose from list {"30", "40", "50", "60", "70", "80", "90", "100"} with title "PhotoResize" with prompt (my txt("chooseQuality", appLanguage)) default items {(qualityValue as text)} OK button name (my txt("ok", appLanguage)) cancel button name (my txt("cancel", appLanguage))
	if pickedList is false then return missing value
	return (item 1 of pickedList) as integer
end chooseJpegQuality

on currentLanguage()
	set value to my readDefault("language", "uk")
	if value is "en" then return "en"
	return "uk"
end currentLanguage

on currentDefaultSize()
	set value to my readDefault("defaultSize", "640")
	try
		set numericValue to value as integer
		if numericValue > 0 then return numericValue
	end try
	return 640
end currentDefaultSize

on currentDefaultQuality()
	set value to my readDefault("defaultQuality", "90")
	try
		set numericValue to value as integer
		if numericValue is in {30, 40, 50, 60, 70, 80, 90, 100} then return numericValue
	end try
	return 90
end currentDefaultQuality

on defaultSizeListItem(sizeValue, appLanguage)
	if sizeValue is in {640, 1024, 1280, 1920} then return sizeValue as text
	return my txt("customSize", appLanguage)
end defaultSizeListItem

on settingsSummary(appLanguage)
	return (my txt("languageLabel", appLanguage)) & ": " & (my languageName(appLanguage)) & return & (my txt("defaultSizeLabel", appLanguage)) & ": " & (my currentDefaultSize() as text) & return & (my txt("defaultQualityLabel", appLanguage)) & ": " & (my currentDefaultQuality() as text)
end settingsSummary

on languageName(appLanguage)
	if appLanguage is "en" then return "English"
	return "Українська"
end languageName

on validPositiveInteger(rawValue, appLanguage)
	try
		set numericValue to rawValue as integer
		if numericValue > 0 then return numericValue
	end try
	display dialog (my txt("invalidSize", appLanguage)) buttons {my txt("ok", appLanguage)} default button (my txt("ok", appLanguage)) with icon caution with title "PhotoResize"
	return missing value
end validPositiveInteger

on readDefault(keyName, fallbackValue)
	try
		return do shell script "/usr/bin/defaults read " & defaultsDomain & " " & keyName
	on error
		return fallbackValue
	end try
end readDefault

on writeDefault(keyName, valueText)
	do shell script "/usr/bin/defaults write " & defaultsDomain & " " & keyName & " " & quoted form of valueText
end writeDefault

on finderSelection()
	try
		tell application "Finder"
			set selectedItems to selection as alias list
		end tell
		return selectedItems
	on error
		return {}
	end try
end finderSelection

on txt(keyName, appLanguage)
	if appLanguage is "en" then
		if keyName is "ok" then return "OK"
		if keyName is "cancel" then return "Cancel"
		if keyName is "doneTitle" then return "PhotoResize finished"
		if keyName is "errorTitle" then return "PhotoResize error"
		if keyName is "settingsTitle" then return "Settings"
		if keyName is "settingsLanguage" then return "Language"
		if keyName is "settingsSize" then return "Default size"
		if keyName is "settingsQuality" then return "Default JPEG quality"
		if keyName is "settingsReset" then return "Reset settings"
		if keyName is "settingsDone" then return "Done"
		if keyName is "chooseLanguage" then return "Choose language:"
		if keyName is "chooseDefaultSize" then return "Choose default size:"
		if keyName is "chooseDefaultQuality" then return "Choose default JPEG quality:"
		if keyName is "chooseSize" then return "Choose resize size:"
		if keyName is "chooseQuality" then return "JPEG quality:"
		if keyName is "customSize" then return "Custom size"
		if keyName is "enterSize" then return "Enter the maximum longer-side size in pixels."
		if keyName is "invalidSize" then return "Size must be a positive number."
		if keyName is "reset" then return "Reset"
		if keyName is "resetConfirm" then return "Reset PhotoResize settings?"
		if keyName is "languageLabel" then return "Language"
		if keyName is "defaultSizeLabel" then return "Default size"
		if keyName is "defaultQualityLabel" then return "Default JPEG quality"
	else
		if keyName is "ok" then return "OK"
		if keyName is "cancel" then return "Скасувати"
		if keyName is "doneTitle" then return "PhotoResize завершив роботу"
		if keyName is "errorTitle" then return "PhotoResize: помилка"
		if keyName is "settingsTitle" then return "Налаштування"
		if keyName is "settingsLanguage" then return "Мова"
		if keyName is "settingsSize" then return "Розмір за замовчуванням"
		if keyName is "settingsQuality" then return "Якість JPEG за замовчуванням"
		if keyName is "settingsReset" then return "Скинути налаштування"
		if keyName is "settingsDone" then return "Готово"
		if keyName is "chooseLanguage" then return "Вибери мову:"
		if keyName is "chooseDefaultSize" then return "Вибери розмір за замовчуванням:"
		if keyName is "chooseDefaultQuality" then return "Вибери якість JPEG за замовчуванням:"
		if keyName is "chooseSize" then return "До якого розміру зменшити?"
		if keyName is "chooseQuality" then return "Якість JPEG:"
		if keyName is "customSize" then return "Свій розмір"
		if keyName is "enterSize" then return "Введи максимальний розмір довшої сторони в пікселях."
		if keyName is "invalidSize" then return "Розмір має бути додатним числом."
		if keyName is "reset" then return "Скинути"
		if keyName is "resetConfirm" then return "Скинути налаштування PhotoResize?"
		if keyName is "languageLabel" then return "Мова"
		if keyName is "defaultSizeLabel" then return "Розмір за замовчуванням"
		if keyName is "defaultQualityLabel" then return "Якість JPEG за замовчуванням"
	end if
	return keyName
end txt
