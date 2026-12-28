# Copies the library and the example to another folder with a new, unrelated project, as a user of the library would have them.
# The tests, and with them the friend library, are left out on purpose. The project also has a build specification for an exe. Prints the project's path.
param([Parameter(Mandatory)][string]$Folder)
$ErrorActionPreference = 'Stop'
if (Test-Path $Folder) { throw "$Folder already exists." }
$source = Resolve-Path "$PSScriptRoot\..\.."
New-Item -ItemType Directory "$Folder\Third Party\Examples" | Out-Null
Copy-Item "$source\Color Picker" "$Folder\Third Party" -Recurse
Copy-Item "$source\Examples\Color Picker Example.vi" "$Folder\Third Party\Examples"
Copy-Item "$PSScriptRoot\Unrelated.lvproj" $Folder
"$Folder\Unrelated.lvproj"
