// Writes an app's icon as .icns (also for apps that only ship Assets.car): swift volume_icon.swift <App.app> <out.icns>
import AppKit
let a = CommandLine.arguments
let img = NSWorkspace.shared.icon(forFile: a[1])
let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString + ".iconset")
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] { for k in [1, 2] {
  let px = s * k
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  img.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
  NSGraphicsContext.restoreGraphicsState()
  let n = k == 1 ? "icon_\(s)x\(s).png" : "icon_\(s)x\(s)@2x.png"
  try! rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(n))
}}
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", dir.path, "-o", a[2]]; try! p.run(); p.waitUntilExit()
try? FileManager.default.removeItem(at: dir)
