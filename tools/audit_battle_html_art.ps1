param(
	[Parameter(Mandatory = $true)][string] $AssetRoot,
	[Parameter(Mandatory = $true)][string] $ProjectRoot,
	[switch] $ShowCatalog
)
# Read-only source audit. PowerShell 7 on Windows with System.Drawing.
# Reads structured literals as data, never executes the HTML or downloads a tool.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing.Common
$script:Pixels = [Drawing.Imaging.PixelFormat]::Format32bppArgb
$script:Verified = [Collections.Generic.List[object]]::new()

function Json-Constant([string] $Html, [string] $Name) {
	$match = [regex]::Match($Html, '(?m)^\s*const\s+' + [regex]::Escape($Name) + '\s*=\s*([^\r\n]+)\s*;\s*$')
	if (!$match.Success) { throw "No single-line source constant named $Name" }
	$literal = $match.Groups[1].Value.Trim()
	# The two studios write a two-key object literal instead of JSON.
	if ($Name -eq 'SHEETS') { $literal = $literal -replace '\b(base|tf)\s*:', '"$1":' }
	return ConvertFrom-Json -InputObject $literal
}

function Decode-Png([string] $Uri) {
	if ($Uri -notmatch '^data:image/png;base64,([A-Za-z0-9+/=]+)$') { throw 'Not an embedded PNG URI' }
	return ,[Convert]::FromBase64String($Matches[1])
}

function Pixel-Bytes([Drawing.Bitmap] $Bitmap) {
	$r = [Drawing.Rectangle]::new(0, 0, $Bitmap.Width, $Bitmap.Height)
	$locked = $Bitmap.LockBits($r, [Drawing.Imaging.ImageLockMode]::ReadOnly, $script:Pixels)
	try {
		$rowBytes = $Bitmap.Width * 4
		$buffer = [byte[]]::new($rowBytes * $Bitmap.Height)
		for ($y = 0; $y -lt $Bitmap.Height; $y++) {
			$ptr = [IntPtr]::Add($locked.Scan0, $y * $locked.Stride)
			[Runtime.InteropServices.Marshal]::Copy($ptr, $buffer, $y * $rowBytes, $rowBytes)
		}
		return ,$buffer
	} finally { $Bitmap.UnlockBits($locked) }
}

function Sha256([byte[]] $Buffer) {
	return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Buffer))
}

# Matching-pose cleaned model exports supplied separately; they supersede the
# HTML model sheets only, not any named attack or transformed art.
$script:CleanedBase = @{
	'goku.png' = '51944366B9E55CF5F3FF835D02FA892F544F53D761200CF31F99270CDB4C0B6D'
	'kratos.png' = '4F1DB4E3E0653AE7CF762DCAF96942B76041D85553229411EA89B26AA14FA8EE'
	'batman_arkham.png' = '26210627455D57B8028FF0FE0646DAB5709141D20DF9577372B7BCB7EF3639EE'
}

function Model-Sheet([string] $Source, [string] $File, [byte[]] $Embedded) {
	$path = Join-Path $ProjectRoot "assets/battle/sheets/$File"
	$selected = [IO.File]::ReadAllBytes($path)
	if ($script:CleanedBase.ContainsKey($File)) {
		if ((Sha256 $selected) -ne $script:CleanedBase[$File]) { throw "Clean pack digest differs for $File" }
		$Source = 'humanmon_all_characters_clean_pack.zip'
	} elseif ((Sha256 $selected) -ne (Sha256 $Embedded)) {
		throw "$Source does not match the runtime model file $File"
	}
	$script:Verified.Add([pscustomobject]@{ Source = $Source; Kind = 'model'; File = $File; Frames = 24 })
}

function Move-Atlas([string] $Source, [string] $File, [int] $Frames, [byte[]] $OriginalPng) {
	$runtimePath = Join-Path $ProjectRoot "assets/battle/move_strips/$File"
	$memory = [IO.MemoryStream]::new($OriginalPng)
	$original = [Drawing.Bitmap]::new($memory)
	$atlas = [Drawing.Bitmap]::new($runtimePath)
	try {
		$frameWidth = 384
		$frameHeight = 128
		$columns = 8
		$rows = [int][Math]::Ceiling($Frames / [double]$columns)
		if ($original.Width -ne $Frames * $frameWidth -or $original.Height -ne $frameHeight -or
				$atlas.Width -ne $columns * $frameWidth -or $atlas.Height -ne $rows * $frameHeight) {
			throw "Unexpected source or runtime atlas dimensions for $File"
		}
		$sourcePixels = Pixel-Bytes $original
		$packed = Pixel-Bytes $atlas
		$inverse = [byte[]]::new($sourcePixels.Length)
		for ($i = 0; $i -lt $Frames; $i++) {
			$tileY = [int][Math]::Floor($i / [double]$columns) * $frameHeight
			$tileX = ($i % $columns) * $frameWidth
			for ($y = 0; $y -lt $frameHeight; $y++) {
				$from = (($tileY + $y) * $atlas.Width + $tileX) * 4
				$to = ($y * $original.Width + $i * $frameWidth) * 4
				[Buffer]::BlockCopy($packed, $from, $inverse, $to, $frameWidth * 4)
			}
		}
		if ((Sha256 $sourcePixels) -ne (Sha256 $inverse)) { throw "Decoded attack art differs from $Source for $File" }
		$script:Verified.Add([pscustomobject]@{ Source = $Source; Kind = 'move'; File = $File; Frames = $Frames })
	} finally {
		$original.Dispose()
		$atlas.Dispose()
		$memory.Dispose()
	}
}

function Pack-Bytes([string] $Dir, [string] $Relative) {
	if ($Relative -notmatch '^strips/[a-z0-9_]+_strip\.png$') { throw "Invalid strip path: $Relative" }
	return ,[IO.File]::ReadAllBytes((Join-Path $Dir $Relative))
}

$studioNames = @(
	@('batch_01_pro_moves', 'battle_move_previewer.html', 'ENTRIES'),
	@('batch_02_pro_moves', 'battle_move_previewer_batch2.html', 'MANIFEST')
)
foreach ($studio in $studioNames) {
	$dir = Join-Path $AssetRoot $studio[0]
	$html = [IO.File]::ReadAllText((Join-Path $dir $studio[1]))
	$record = Json-Constant $html $studio[2]
	$entries = if ($studio[2] -eq 'MANIFEST') { $record.entries } else { $record }
	foreach ($e in $entries) {
		$form = if ($e.palette_key -eq 'classic') { 'classic' } else { 'transformed' }
		$runtime = '{0}_{1}_{2}.png' -f $e.character_id, $form, $e.move_id
		Move-Atlas $studio[1] $runtime ([int] $e.frame_count) (Pack-Bytes $dir $e.sheet)
	}
}

$dir = Join-Path $AssetRoot 'batch_03_character_animations_v6'
$file = 'humanmon_batch3_animations_studio.html'
$html = [IO.File]::ReadAllText((Join-Path $dir $file))
foreach ($e in (Json-Constant $html 'ROSTER')) {
	Model-Sheet $file ($e.id + '.png') (Decode-Png $e.baseSheet)
	Model-Sheet $file ($e.tfSlug + '.png') (Decode-Png $e.tfSheet)
}

# Named Batch 3 attacks were delivered as an authored v7 bank, but the
# available v6 HTML only supplies the 16 model sheets above.
$dir = Join-Path $AssetRoot 'batch_03_pro_moves_v7'
$file = 'pro_moves_manifest_batch3.json'
$manifest = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $dir $file)))
foreach ($fighter in $manifest.fighters) {
	foreach ($move in $fighter.moves) {
		Move-Atlas $file ("$($fighter.id)_classic_$($move.id).png") ([int] $move.frames) (Pack-Bytes $dir $move.base_strip)
		Move-Atlas $file ("$($fighter.id)_transformed_$($move.id).png") ([int] $move.frames) (Pack-Bytes $dir $move.transform_strip)
	}
}

$studios = @(
	@('batman_8_moves_overhaul', 'humanmon_batman_8moves_overhaul_studio.html', 'batman_arkham', 'batman_arkham.png', 'batman_arkham_armoured.png'),
	@('gojo_overhaul', 'humanmon_gojo_overhaul_studio.html', 'gojo_satoru', 'gojo.png', 'gojo_six_eyes.png')
)
foreach ($studio in $studios) {
	$dir = Join-Path $AssetRoot $studio[0]
	$html = [IO.File]::ReadAllText((Join-Path $dir $studio[1]))
	$sheets = Json-Constant $html 'SHEETS'
	Model-Sheet $studio[1] $studio[3] (Decode-Png $sheets.base)
	Model-Sheet $studio[1] $studio[4] (Decode-Png $sheets.tf)
	foreach ($e in (Json-Constant $html 'MOVES')) {
		# Preserve existing serialized asset paths even though the in-game
		# Arkham actor now owns both the fighter and vehicle move kits.
		$id = if ($e.cat -eq 'special') { 'batman_batmobile' } else { $studio[2] }
		Move-Atlas $studio[1] ("$($id)_classic_$($e.id).png") ([int] $e.frames) (Decode-Png $e.baseUrl)
		Move-Atlas $studio[1] ("$($id)_transformed_$($e.id).png") ([int] $e.frames) (Decode-Png $e.tfUrl)
	}
}

$script:Verified | Group-Object Source, Kind | ForEach-Object {
	$frames = ($_.Group | Measure-Object -Property Frames -Sum).Sum
	'{0}: {1} files / {2} frames' -f $_.Name, $_.Count, $frames
}
$expected = 180
if ($script:Verified.Count -ne $expected) { throw "Only $($script:Verified.Count)/$expected source/runtime files matched" }
'Verified all {0} runtime assets against the supplied source set.' -f $script:Verified.Count

if ($ShowCatalog) { $script:Verified | Sort-Object Source, Kind, File | Format-Table Source, Kind, File, Frames -AutoSize }
