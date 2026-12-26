import Domain
import SwiftUI

struct ShareCardCanvasBackground: View {
    let kind: ShareCardKind

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(rect), with: .color(DesignTokens.ColorToken.paper))
            let breakthrough = kind == .singlePB
            let center = CGPoint(
                x: size.width * 0.5,
                y: size.height * (breakthrough ? 0.36 : 0.33)
            )
            let radius = hypot(max(center.x, size.width - center.x), max(center.y, size.height - center.y))
            let colors: [Color] = breakthrough
                ? [DesignTokens.ColorToken.amberFill, DesignTokens.ColorToken.noteFill, DesignTokens.ColorToken.paper]
                : [DesignTokens.ColorToken.cream, DesignTokens.ColorToken.paper.opacity(0.72), DesignTokens.ColorToken.paper]
            context.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(colors: colors),
                    center: center,
                    startRadius: 0,
                    endRadius: radius
                )
            )
        }
    }
}

struct ShareSunBadge: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 44
            context.scaleBy(x: scale, y: scale)
            context.fill(Path(ellipseIn: CGRect(x: 8, y: 8, width: 28, height: 28)), with: .color(Color(red: 1, green: 0.812, blue: 0.580)))
            for angle in stride(from: 0, through: 315, by: 45) {
                var ray = Path()
                ray.move(to: CGPoint(x: 22, y: 2))
                ray.addLine(to: CGPoint(x: 22, y: 5))
                let rotated = ray.applying(
                    CGAffineTransform(translationX: 22, y: 22)
                        .rotated(by: CGFloat(angle) * .pi / 180)
                        .translatedBy(x: -22, y: -22)
                )
                context.stroke(rotated, with: .color(Color(red: 0.929, green: 0.569, blue: 0.278)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            var face = Path()
            face.move(to: CGPoint(x: 17, y: 19))
            face.addLine(to: CGPoint(x: 17, y: 21))
            face.move(to: CGPoint(x: 27, y: 19))
            face.addLine(to: CGPoint(x: 27, y: 21))
            face.move(to: CGPoint(x: 18, y: 26))
            face.addQuadCurve(to: CGPoint(x: 26, y: 26), control: CGPoint(x: 22, y: 31))
            context.stroke(face, with: .color(Color(red: 0.459, green: 0.263, blue: 0.157)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

struct ShareSproutBadge: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 24
            context.scaleBy(x: scale, y: scale)
            let path = SVGPath.make("M12 22V13Q3 14 3 5Q12 5 12 13Q12 3 22 3Q22 13 12 13")
            context.stroke(path, with: .color(DesignTokens.ColorToken.choiceStrong), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

struct ShareCheckBadge: View {
    var size: CGFloat = 26
    var body: some View {
        ZStack {
            Circle().fill(DesignTokens.ColorToken.choice)
            Canvas { context, canvas in
                let scale = min(canvas.width, canvas.height) / 64
                context.scaleBy(x: scale, y: scale)
                let path = SVGPath.make("M16 32l11 11 21-23")
                context.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            }
            .padding(size * 0.08)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct ShareMedalBadge: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 96
            let sy = size.height / 108
            context.scaleBy(x: sx, y: sy)
            context.fill(SVGPath.make("M21 63L9 107l22-10 13 10 6-34 6 34 14-10 19 10-13-46Z"), with: .color(DesignTokens.ColorToken.dad))
            context.fill(Path(ellipseIn: CGRect(x: 4, y: 1, width: 88, height: 88)), with: .color(DesignTokens.ColorToken.honey))
            context.fill(Path(ellipseIn: CGRect(x: 14, y: 11, width: 68, height: 68)), with: .color(DesignTokens.ColorToken.amberFill))
            context.fill(SVGPath.make("M48 18l8 17 19 3-14 13 4 19-17-9-17 9 4-19-14-13 19-3Z"), with: .color(DesignTokens.ColorToken.dad))
        }
        .accessibilityHidden(true)
    }
}

struct ShareStarBadge: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 64
            context.scaleBy(x: scale, y: scale)
            var star = Path()
            let center = CGPoint(x: 32, y: 33)
            for i in 0..<10 {
                let angle = CGFloat(i) * .pi / 5 - .pi / 2
                let radius: CGFloat = i.isMultiple(of: 2) ? 28 : 15
                let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                if i == 0 { star.move(to: point) } else { star.addLine(to: point) }
            }
            star.closeSubpath()
            context.fill(star, with: .color(DesignTokens.ColorToken.confettiMint))
            context.stroke(star, with: .color(DesignTokens.ColorToken.confettiMint), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: 24, y: 29, width: 4, height: 4)), with: .color(DesignTokens.ColorToken.ink))
            context.fill(Path(ellipseIn: CGRect(x: 36, y: 29, width: 4, height: 4)), with: .color(DesignTokens.ColorToken.ink))
            var mouth = Path()
            mouth.move(to: CGPoint(x: 27, y: 37))
            mouth.addQuadCurve(to: CGPoint(x: 37, y: 37), control: CGPoint(x: 32, y: 43))
            context.stroke(mouth, with: .color(DesignTokens.ColorToken.ink), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

struct SharePianoIcon: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 64
            context.scaleBy(x: scale, y: scale)
            context.fill(Path(roundedRect: CGRect(x: 3, y: 11, width: 58, height: 43), cornerRadius: 8), with: .color(Color(red: 0.278, green: 0.329, blue: 0.478)))
            context.fill(Path(roundedRect: CGRect(x: 7, y: 22, width: 50, height: 27), cornerRadius: 3), with: .color(.white))
            var keys = Path()
            keys.move(to: CGPoint(x: 17, y: 22)); keys.addLine(to: CGPoint(x: 17, y: 49))
            keys.move(to: CGPoint(x: 27, y: 49)); keys.addLine(to: CGPoint(x: 27, y: 22))
            keys.move(to: CGPoint(x: 37, y: 22)); keys.addLine(to: CGPoint(x: 37, y: 49))
            keys.move(to: CGPoint(x: 47, y: 49)); keys.addLine(to: CGPoint(x: 47, y: 22))
            context.stroke(keys, with: .color(Color(red: 0.494, green: 0.522, blue: 0.667)), lineWidth: 1)
            var blacks = Path()
            blacks.move(to: CGPoint(x: 17, y: 22)); blacks.addLine(to: CGPoint(x: 17, y: 38))
            blacks.move(to: CGPoint(x: 27, y: 38)); blacks.addLine(to: CGPoint(x: 27, y: 22))
            blacks.move(to: CGPoint(x: 47, y: 22)); blacks.addLine(to: CGPoint(x: 47, y: 38))
            context.stroke(blacks, with: .color(Color(red: 0.188, green: 0.224, blue: 0.337)), style: StrokeStyle(lineWidth: 6, lineCap: .butt))
            context.fill(Path(ellipseIn: CGRect(x: 10, y: 15, width: 4, height: 4)), with: .color(Color(red: 0.439, green: 0.863, blue: 0.694)))
        }
        .accessibilityHidden(true)
    }
}

struct ShareDanceIcon: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 64
            context.scaleBy(x: scale, y: scale)
            context.fill(SVGPath.make("M20 5h5q7 13 14 0h5l1 17q-7 4-4 8L59 50Q32 66 5 50l18-20q3-4-4-8Z"), with: .color(Color(red: 0.910, green: 0.400, blue: 0.533)))
            context.fill(SVGPath.make("M27 30L16 55Q32 61 48 55L37 30"), with: .color(Color(red: 1, green: 0.624, blue: 0.714)))
            var belt = Path()
            belt.move(to: CGPoint(x: 23, y: 28))
            belt.addLine(to: CGPoint(x: 41, y: 28))
            context.stroke(belt, with: .color(Color(red: 1, green: 0.859, blue: 0.463)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

struct ShareRopeIcon: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 64
            context.scaleBy(x: scale, y: scale)
            context.stroke(
                SVGPath.make("M11 28C-5 60 36 69 39 45S17 26 24 46S72 52 52 24"),
                with: .color(Color(red: 0.161, green: 0.616, blue: 0.580)),
                style: StrokeStyle(lineWidth: 5, lineCap: .round)
            )
            var handles = Path()
            handles.move(to: CGPoint(x: 10, y: 28)); handles.addLine(to: CGPoint(x: 19, y: 9))
            handles.move(to: CGPoint(x: 53, y: 26)); handles.addLine(to: CGPoint(x: 43, y: 8))
            context.stroke(handles, with: .color(Color(red: 0.929, green: 0.569, blue: 0.278)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

struct ShareSoccerIcon: View {
    var body: some View {
        Canvas { context, size in
            let inset = min(size.width, size.height) * 0.08
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
            context.fill(Path(ellipseIn: rect), with: .color(.white))
            context.stroke(Path(ellipseIn: rect), with: .color(DesignTokens.ColorToken.ink), lineWidth: max(2, size.width * 0.06))
            let cx = size.width / 2
            let cy = size.height / 2
            var pent = Path()
            for i in 0..<5 {
                let angle = CGFloat(i) * 2 * .pi / 5 - .pi / 2
                let point = CGPoint(x: cx + cos(angle) * size.width * 0.16, y: cy + sin(angle) * size.height * 0.16)
                if i == 0 { pent.move(to: point) } else { pent.addLine(to: point) }
            }
            pent.closeSubpath()
            context.fill(pent, with: .color(DesignTokens.ColorToken.ink))
        }
        .accessibilityHidden(true)
    }
}

struct ShareCustomGlyph: View {
    let illustration: ShareCardIllustration
    var body: some View {
        Image(systemName: Self.symbol(for: illustration))
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(DesignTokens.ColorToken.dad)
            .accessibilityHidden(true)
    }

    private static func symbol(for illustration: ShareCardIllustration) -> String {
        switch illustration {
        case .brush: return "paintbrush.pointed"
        case .book: return "book"
        case .music: return "music.note"
        case .pencil: return "pencil"
        case .leaf: return "leaf"
        case .heart: return "heart"
        case .flag: return "flag"
        case .paint: return "paintpalette"
        case .run: return "figure.run"
        case .swim: return "figure.pool.swim"
        case .bike: return "bicycle"
        default: return "star.fill"
        }
    }
}

struct ShareItemIcon: View {
    let illustration: ShareCardIllustration
    var body: some View {
        switch illustration {
        case .piano, .pianoHero: SharePianoIcon()
        case .dance: ShareDanceIcon()
        case .rope, .ropeHero: ShareRopeIcon()
        case .juggling: ShareSoccerIcon()
        case .englishDaily: EnglishDailyPresetIcon()
        case .reading: ReadingPresetIcon()
        case .star: ShareStarBadge()
        default: ShareCustomGlyph(illustration: illustration)
        }
    }
}

struct SharePianoHero: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 720
            let sy = size.height / 300
            context.scaleBy(x: sx, y: sy)
            context.fill(Path(ellipseIn: CGRect(x: 213, y: 264, width: 294, height: 24)), with: .color(Color(red: 0.278, green: 0.329, blue: 0.478).opacity(0.1)))

            var piano = context
            piano.translateBy(x: 200, y: -10)
            piano.scaleBy(x: 5, y: 5)
            piano.rotate(by: .degrees(-5))
            piano.translateBy(x: -32, y: -32)
            // After translate 200,-10 scale 5 rotate -5 around 32,32: draw in 64 space then transform.
            piano.concatenate(CGAffineTransform(translationX: 32, y: 32).rotated(by: 0))
            drawPiano(in: &piano)

            var noteL = context
            noteL.translateBy(x: 121, y: 146)
            noteL.rotate(by: .degrees(-13))
            noteL.translateBy(x: -121, y: -146)
            noteL.fill(Path(ellipseIn: CGRect(x: 89, y: 141, width: 38, height: 28)), with: .color(Color(red: 0.161, green: 0.616, blue: 0.580)))
            noteL.fill(SVGPath.make("M116 155V79q7 10 34 17v20l-23-10v49Z"), with: .color(Color(red: 0.161, green: 0.616, blue: 0.580)))

            var noteR = context
            noteR.translateBy(x: 600, y: 120)
            noteR.rotate(by: .degrees(13))
            noteR.translateBy(x: -600, y: -120)
            let purple = Color(red: 0.451, green: 0.322, blue: 0.737)
            noteR.fill(Path(ellipseIn: CGRect(x: 548, y: 134, width: 34, height: 26)), with: .color(purple))
            noteR.fill(Path(ellipseIn: CGRect(x: 609, y: 115, width: 34, height: 26)), with: .color(purple))
            noteR.fill(SVGPath.make("M571 147V75l72-22v75h-10V76l-51 15v56Z"), with: .color(purple))

            context.fill(SVGPath.make("M176 221l5-16 6 16 16 6-16 5-6 17-5-17-16-5ZM530 44l5-16 6 16 16 6-16 5-6 17-5-17-16-5Z"), with: .color(DesignTokens.ColorToken.confettiMint))
            context.fill(Path(ellipseIn: CGRect(x: 158, y: 42, width: 16, height: 16)), with: .color(DesignTokens.ColorToken.confettiPurple))
            context.fill(Path(ellipseIn: CGRect(x: 580, y: 207, width: 18, height: 18)), with: .color(Color(red: 0.161, green: 0.616, blue: 0.580)))
        }
        .accessibilityHidden(true)
    }

    private func drawPiano(in context: inout GraphicsContext) {
        context.fill(Path(roundedRect: CGRect(x: 3, y: 11, width: 58, height: 43), cornerRadius: 8), with: .color(Color(red: 0.278, green: 0.329, blue: 0.478)))
        context.fill(Path(roundedRect: CGRect(x: 7, y: 22, width: 50, height: 27), cornerRadius: 3), with: .color(.white))
        var keys = Path()
        keys.move(to: CGPoint(x: 17, y: 22)); keys.addLine(to: CGPoint(x: 17, y: 49))
        keys.move(to: CGPoint(x: 27, y: 49)); keys.addLine(to: CGPoint(x: 27, y: 22))
        keys.move(to: CGPoint(x: 37, y: 22)); keys.addLine(to: CGPoint(x: 37, y: 49))
        keys.move(to: CGPoint(x: 47, y: 49)); keys.addLine(to: CGPoint(x: 47, y: 22))
        context.stroke(keys, with: .color(Color(red: 0.494, green: 0.522, blue: 0.667)), lineWidth: 1)
        var blacks = Path()
        blacks.move(to: CGPoint(x: 17, y: 22)); blacks.addLine(to: CGPoint(x: 17, y: 38))
        blacks.move(to: CGPoint(x: 27, y: 38)); blacks.addLine(to: CGPoint(x: 27, y: 22))
        blacks.move(to: CGPoint(x: 47, y: 22)); blacks.addLine(to: CGPoint(x: 47, y: 38))
        context.stroke(blacks, with: .color(Color(red: 0.188, green: 0.224, blue: 0.337)), style: StrokeStyle(lineWidth: 6))
        context.fill(Path(ellipseIn: CGRect(x: 10, y: 15, width: 4, height: 4)), with: .color(Color(red: 0.439, green: 0.863, blue: 0.694)))
    }
}

struct ShareRopeHero: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 720
            let sy = size.height / 300
            context.scaleBy(x: sx, y: sy)
            var rope = context
            rope.translateBy(x: 205, y: -6)
            rope.scaleBy(x: 4.84, y: 4.84)
            rope.stroke(
                SVGPath.make("M11 28C-5 60 36 69 39 45S17 26 24 46S72 52 52 24"),
                with: .color(Color(red: 0.161, green: 0.616, blue: 0.580)),
                style: StrokeStyle(lineWidth: 5, lineCap: .round)
            )
            var handles = Path()
            handles.move(to: CGPoint(x: 10, y: 28)); handles.addLine(to: CGPoint(x: 19, y: 9))
            handles.move(to: CGPoint(x: 53, y: 26)); handles.addLine(to: CGPoint(x: 43, y: 8))
            rope.stroke(handles, with: .color(Color(red: 0.929, green: 0.569, blue: 0.278)), style: StrokeStyle(lineWidth: 10, lineCap: .round))

            var confetti = context
            confetti.translateBy(x: -105, y: -42)
            confetti.scaleBy(x: 1.5, y: 1.5)
            let pieces: [(CGFloat, CGFloat, CGFloat, CGFloat, Color, Int)] = [
                (118, 142, 0, 1.0, DesignTokens.ColorToken.confettiSun, 0),
                (175, 67, 39, 1.36, DesignTokens.ColorToken.confettiMint, 1),
                (442, 41, 78, 1.72, DesignTokens.ColorToken.confettiCoral, 2),
                (475, 104, 117, 1.0, DesignTokens.ColorToken.confettiPurple, 0),
                (526, 177, 156, 1.36, DesignTokens.ColorToken.confettiSun, 1),
                (86, 82, 195, 1.72, DesignTokens.ColorToken.confettiMint, 2),
                (174, 191, 234, 1.0, DesignTokens.ColorToken.confettiCoral, 0),
                (394, 218, 273, 1.36, DesignTokens.ColorToken.confettiPurple, 1),
                (144, 38, 312, 1.72, DesignTokens.ColorToken.confettiSun, 2),
                (458, 175, 351, 1.0, DesignTokens.ColorToken.confettiMint, 0),
                (69, 201, 390, 1.36, DesignTokens.ColorToken.confettiCoral, 1),
                (548, 126, 429, 1.72, DesignTokens.ColorToken.confettiPurple, 2),
                (218, 44, 468, 1.0, DesignTokens.ColorToken.confettiSun, 0)
            ]
            for piece in pieces {
                var item = confetti
                item.translateBy(x: piece.0, y: piece.1)
                item.rotate(by: .degrees(piece.2))
                item.scaleBy(x: piece.3, y: piece.3)
                switch piece.5 {
                case 0:
                    item.fill(SVGPath.make("M0-12Q2-2 10 0Q1 1 0 12Q-2 2-10 0Q-1-1 0-12"), with: .color(piece.4))
                case 1:
                    item.fill(Path(CGRect(x: -3, y: -6, width: 6, height: 12)), with: .color(piece.4))
                default:
                    item.fill(Path(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 8)), with: .color(piece.4))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct ShareHeroArt: View {
    let illustration: ShareCardIllustration
    var body: some View {
        Group {
            switch illustration {
            case .pianoHero: SharePianoHero()
            case .ropeHero: ShareRopeHero()
            default:
                ShareItemIcon(illustration: illustration)
                    .scaledToFit()
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}
