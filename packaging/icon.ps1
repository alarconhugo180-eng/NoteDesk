using namespace System.Windows
using namespace System.Windows.Media
using namespace System.Windows.Media.Imaging
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore,WindowsBase
$visual=[DrawingVisual]::new()
$draw=$visual.RenderOpen()
$gradient=[LinearGradientBrush]::new([ColorConverter]::ConvertFromString('#8272ff'),[ColorConverter]::ConvertFromString('#392ac0'),65.0)
$draw.DrawRoundedRectangle($gradient,$null,[Rect]::new(6,6,244,244),54,54)
$draw.DrawRoundedRectangle([Brushes]::White,$null,[Rect]::new(59,41,141,174),18,18)
$draw.DrawRectangle([SolidColorBrush]::new([ColorConverter]::ConvertFromString('#ded9ff')),$null,[Rect]::new(80,41,8,174))
$violet=[SolidColorBrush]::new([ColorConverter]::ConvertFromString('#5342d6'))
$draw.DrawRoundedRectangle($violet,$null,[Rect]::new(104,71,70,10),5,5)
$draw.DrawRoundedRectangle($violet,$null,[Rect]::new(104,94,44,10),5,5)
$draw.DrawGeometry([SolidColorBrush]::new([ColorConverter]::ConvertFromString('#23d9c0')),$null,[Geometry]::Parse('M 131,183 L 203,111 Q 211,103 219,111 L 228,120 Q 236,128 228,136 L 156,208 L 120,219 Z'))
$draw.DrawGeometry($violet,$null,[Geometry]::Parse('M 131,183 L 156,208 L 120,219 Z'))
$draw.Close()
$sizes=@(16,24,32,48,64,128,256)
$chunks=@()
foreach ($s in $sizes) {
  $bitmap=[RenderTargetBitmap]::new($s,$s,96*$s/256,96*$s/256,[PixelFormats]::Pbgra32)
  $bitmap.Render($visual)
  $encoder=[PngBitmapEncoder]::new()
  $encoder.Frames.Add([BitmapFrame]::Create($bitmap))
  $memory=[IO.MemoryStream]::new()
  $encoder.Save($memory)
  $chunks+=,($memory.ToArray())
  $memory.Dispose()
}
[IO.File]::WriteAllBytes("$PSScriptRoot\..\assets\notedesk.png",$chunks[-1])
$out=[IO.BinaryWriter]::new([IO.File]::Create("$PSScriptRoot\..\windows\runner\resources\app_icon.ico"))
try {
  $out.Write([uint16]0)
  $out.Write([uint16]1)
  $out.Write([uint16]$sizes.Count)
  $offset=6+16*$sizes.Count
  for($i=0;$i -lt $sizes.Count;$i++){
    $d=[byte]($sizes[$i]%256)
    $out.Write([byte[]]@($d,$d,0,0,1,0,32,0))
    $out.Write([int]$chunks[$i].Length)
    $out.Write([int]$offset)
    $offset+=$chunks[$i].Length
  }
  foreach($chunk in $chunks){$out.Write([byte[]]$chunk)}
} finally {$out.Dispose()}
