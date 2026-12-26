import SwiftUI

enum SVGPath {
    static func make(_ d: String) -> Path {
        var path = Path()
        var index = d.startIndex
        var command: Character = "M"
        var current = CGPoint.zero
        var start = CGPoint.zero
        var lastControl: CGPoint?

        func skip() {
            while index < d.endIndex, d[index].isWhitespace || d[index] == "," {
                index = d.index(after: index)
            }
        }

        func readNumber() -> CGFloat? {
            skip()
            guard index < d.endIndex else { return nil }
            let begin = index
            if d[index] == "+" || d[index] == "-" {
                index = d.index(after: index)
            }
            var sawDigit = false
            while index < d.endIndex, d[index].isNumber {
                sawDigit = true
                index = d.index(after: index)
            }
            if index < d.endIndex, d[index] == "." {
                index = d.index(after: index)
                while index < d.endIndex, d[index].isNumber {
                    sawDigit = true
                    index = d.index(after: index)
                }
            }
            guard sawDigit else {
                index = begin
                return nil
            }
            return CGFloat(Double(d[begin..<index]) ?? 0)
        }

        func readPoint(relative: Bool) -> CGPoint? {
            guard let x = readNumber(), let y = readNumber() else { return nil }
            if relative { return CGPoint(x: current.x + x, y: current.y + y) }
            return CGPoint(x: x, y: y)
        }

        while index < d.endIndex {
            skip()
            guard index < d.endIndex else { break }
            let ch = d[index]
            if ch.isLetter {
                command = ch
                index = d.index(after: index)
            }
            let relative = command.isLowercase
            switch command.uppercased() {
            case "M":
                guard let point = readPoint(relative: relative) else { return path }
                path.move(to: point)
                current = point
                start = point
                lastControl = nil
                command = relative ? "l" : "L"
            case "L":
                guard let point = readPoint(relative: relative) else { return path }
                path.addLine(to: point)
                current = point
                lastControl = nil
            case "H":
                guard let x = readNumber() else { return path }
                let point = CGPoint(x: relative ? current.x + x : x, y: current.y)
                path.addLine(to: point)
                current = point
                lastControl = nil
            case "V":
                guard let y = readNumber() else { return path }
                let point = CGPoint(x: current.x, y: relative ? current.y + y : y)
                path.addLine(to: point)
                current = point
                lastControl = nil
            case "C":
                guard let c1 = readPoint(relative: relative),
                      let c2 = readPoint(relative: relative),
                      let end = readPoint(relative: relative)
                else { return path }
                path.addCurve(to: end, control1: c1, control2: c2)
                current = end
                lastControl = c2
            case "Q":
                guard let control = readPoint(relative: relative),
                      let end = readPoint(relative: relative)
                else { return path }
                path.addQuadCurve(to: end, control: control)
                current = end
                lastControl = control
            case "Z":
                path.closeSubpath()
                current = start
                lastControl = nil
            default:
                return path
            }
            _ = lastControl
        }
        return path
    }
}
