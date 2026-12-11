Add-Type -AssemblyName System.Drawing

$w = 2800
$h = 1800
$bmp = New-Object System.Drawing.Bitmap($w, $h)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$g.Clear([System.Drawing.Color]::White)

$titleFont = New-Object System.Drawing.Font('Arial', 28, [System.Drawing.FontStyle]::Bold)
$headerFont = New-Object System.Drawing.Font('Arial', 22, [System.Drawing.FontStyle]::Bold)
$fieldFont = New-Object System.Drawing.Font('Consolas', 17)
$labelFont = New-Object System.Drawing.Font('Arial', 18, [System.Drawing.FontStyle]::Bold)
$smallFont = New-Object System.Drawing.Font('Arial', 15)
$blue = [System.Drawing.Color]::FromArgb(52, 94, 151)
$line = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(45, 55, 70), 3)
$rel = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(40, 100, 170), 5)
$rel.EndCap = [System.Drawing.Drawing2D.LineCap]::Triangle
$brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Black)
$headerBrush = New-Object System.Drawing.SolidBrush($blue)
$noteBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 242, 250))

$g.DrawString('ER diagram: service center database (schema sc)', $titleFont, $brush, 690, 25)
$g.DrawString('PK = primary key    FK = foreign key    1:N = one-to-many', $smallFont, $brush, 820, 75)

function Draw-Table($x, $y, $width, $name, $rows) {
    $rowH = 43
    $height = 58 + ($rows.Count * $rowH)
    $g.FillRectangle($headerBrush, $x, $y, $width, 58)
    $g.DrawRectangle($line, $x, $y, $width, $height)
    $g.DrawString($name, $headerFont, [System.Drawing.Brushes]::White, $x + 18, $y + 12)
    for ($i = 0; $i -lt $rows.Count; $i++) {
        $ry = $y + 58 + ($i * $rowH)
        $g.DrawLine($line, $x, $ry, $x + $width, $ry)
        $g.DrawString($rows[$i], $fieldFont, $brush, $x + 16, $ry + 9)
    }
    return @{ x=$x; y=$y; w=$width; h=$height }
}

$clients = Draw-Table 70 180 720 'clients' @(
    'PK client_id       BIGSERIAL',
    '   full_name       VARCHAR(150) NOT NULL',
    '   phone           VARCHAR(20) NOT NULL',
    '   email           VARCHAR(120) UNIQUE',
    '   address         VARCHAR(255)',
    '   created_at      TIMESTAMPTZ DEFAULT now()'
)
$devices = Draw-Table 960 135 720 'devices' @(
    'PK device_id       BIGSERIAL',
    'FK client_id       BIGINT NOT NULL',
    '   device_type     VARCHAR(80) NOT NULL',
    '   brand           VARCHAR(80)',
    '   model           VARCHAR(120)',
    '   serial_number   VARCHAR(80) UNIQUE',
    '   acquired_at     DATE'
)
$employees = Draw-Table 70 1110 720 'employees' @(
    'PK employee_id     BIGSERIAL',
    '   full_name       VARCHAR(150) NOT NULL',
    '   position        VARCHAR(80) NOT NULL',
    '   phone           VARCHAR(20) NOT NULL',
    '   hired_at        DATE DEFAULT CURRENT_DATE',
    '   is_active       BOOLEAN DEFAULT TRUE'
)
$orders = Draw-Table 1900 240 800 'orders' @(
    'PK order_id        BIGSERIAL',
    'FK device_id       BIGINT NOT NULL',
    'FK employee_id     BIGINT NOT NULL',
    '   received_at     TIMESTAMPTZ DEFAULT now()',
    '   planned_complete_at DATE',
    '   completed_at    TIMESTAMPTZ',
    '   status          VARCHAR(20) CHECK',
    '   problem_desc    TEXT'
)
$services = Draw-Table 960 1110 720 'services' @(
    'PK service_id      BIGSERIAL',
    '   name            VARCHAR(120) UNIQUE',
    '   description     TEXT',
    '   price           NUMERIC(10,2) CHECK >= 0',
    '   is_active       BOOLEAN DEFAULT TRUE'
)
$items = Draw-Table 1900 1110 800 'order_items' @(
    'PK order_item_id   BIGSERIAL',
    'FK order_id        BIGINT NOT NULL',
    'FK service_id      BIGINT NOT NULL',
    '   quantity        INTEGER CHECK > 0',
    '   unit_price      NUMERIC(10,2) CHECK >= 0',
    'UQ (order_id, service_id)'
)

function Rel($x1, $y1, $x2, $y2, $labelX, $labelY, $text) {
    $g.DrawLine($rel, $x1, $y1, $x2, $y2)
    $g.FillRectangle($noteBrush, $labelX - 6, $labelY - 3, 92, 30)
    $g.DrawString($text, $labelFont, $brush, $labelX, $labelY)
}

Rel 790 390 960 390 810 345 '1 : N'
Rel 1680 410 1900 420 1710 360 '1 : N'
Rel 790 1300 1900 610 1250 1180 '1 : N'
Rel 2700 610 1900 1280 2730 835 '1 : N'
Rel 1680 1240 1900 1320 1710 1190 '1 : N'

$g.DrawString('Orders link devices and employees.', $smallFont, $brush, 1010, 1650)
$g.DrawString('order_items implements the M:N relation between orders and services.', $smallFont, $brush, 1010, 1690)

$out = Join-Path $PSScriptRoot '..\design\erd.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$jpegStream = New-Object System.IO.MemoryStream
$jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$jpegParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
$jpegParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, 95L)
$bmp.Save($jpegStream, $jpegCodec, $jpegParams)
$jpeg = $jpegStream.ToArray()
$pdfPath = Join-Path $PSScriptRoot '..\design\erd.pdf'
$pdf = New-Object System.IO.MemoryStream
$ascii = [System.Text.Encoding]::ASCII
$offsets = New-Object System.Collections.Generic.List[long]
function W($s) { $b = $ascii.GetBytes($s); $pdf.Write($b, 0, $b.Length) }
function Obj($n, $body) { $offsets.Add($pdf.Position); W("$n 0 obj`n$body`nendobj`n") }
W("%PDF-1.4`n%$([char]0xE2)$([char]0xE3)$([char]0xCF)$([char]0xD3)`n")
Obj 1 '<< /Type /Catalog /Pages 2 0 R >>'
Obj 2 '<< /Type /Pages /Kids [3 0 R] /Count 1 >>'
Obj 3 '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 1400 900] /Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>'
$offsets.Add($pdf.Position)
W("4 0 obj`n<< /Type /XObject /Subtype /Image /Width 2800 /Height 1800 /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length $($jpeg.Length) >>`nstream`n")
$pdf.Write($jpeg, 0, $jpeg.Length)
W("`nendstream`nendobj`n")
$content = 'q 1400 0 0 900 0 0 cm /Im0 Do Q'
Obj 5 "<< /Length $($content.Length) >>`nstream`n$content`nendstream"
$xref = $pdf.Position
W("xref`n0 6`n0000000000 65535 f `n")
foreach ($o in $offsets) { W(('{0:D10} 00000 n ' -f $o) + "`n") }
W("trailer`n<< /Size 6 /Root 1 0 R >>`nstartxref`n$xref`n%%EOF`n")
[System.IO.File]::WriteAllBytes($pdfPath, $pdf.ToArray())
$jpegStream.Dispose()
$pdf.Dispose()
$g.Dispose()
$bmp.Dispose()
