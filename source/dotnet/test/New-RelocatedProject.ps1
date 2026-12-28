# Copies the library and the example to another folder with a new, unrelated project, as a user of the library would have them.
# The tests, and with them the friend library, are left out on purpose. The project also has a build specification for an exe. Prints the project's path.
param([Parameter(Mandatory)][string]$Folder)
$ErrorActionPreference = 'Stop'
if (Test-Path $Folder) { throw "$Folder already exists." }
$source = Resolve-Path "$PSScriptRoot\..\.."
New-Item -ItemType Directory "$Folder\Third Party\Examples" | Out-Null
Copy-Item "$source\Color Picker" "$Folder\Third Party" -Recurse
Copy-Item "$source\Examples\Color Picker Example.vi" "$Folder\Third Party\Examples"
$template = Get-Content "$source\..\gate1\exe-test\Picker Gate Exe.lvproj" -Raw
$project = $template.Replace('<Item Name="Picker Gate Test.vi" Type="VI" URL="../../labview/Picker Gate Test.vi"/>',
    '<Item Name="Color Picker Example.vi" Type="VI" URL="../Third Party/Examples/Color Picker Example.vi"/>' + "`r`n`t`t" + '<Item Name="Color Picker.lvlib" Type="Library" URL="../Third Party/Color Picker/Color Picker.lvlib"/>')
$project = $project.Replace('Picker Gate Test.vi', 'Color Picker Example.vi').Replace('PickerGateTest', 'ColorPickerExample').Replace('Picker Gate Test', 'Color Picker Example').Replace('../builds', 'exe')
[IO.File]::WriteAllText("$Folder\Unrelated.lvproj", $project)
"$Folder\Unrelated.lvproj"
