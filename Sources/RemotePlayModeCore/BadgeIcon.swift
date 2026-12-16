import CoreGraphics
import Foundation

/// The "Badge" menu bar icon (design: Paper › Scratchpad › "Remote Play Mode · icon").
/// Drawn on a 24×24 grid; `progress` 0 = off (outline + small controller), 1 = on (solid, controller cut out).
public enum BadgeIcon {
    /// Controller from the design file, centred optically at (12, 11.5).
    static let controllerSVG = "M9.2 7.6h5.6a3.4 3.4 0 0 1 3.4 3.4v2.4a1.8 1.8 0 0 1-3.1 1.2l-1-1.1h-4.2l-1 1.1a1.8 1.8 0 0 1-3.1-1.2V11a3.4 3.4 0 0 1 3.4-3.4z"
    static let controllerCentre = CGPoint(x: 12, y: 11.5)
    nonisolated(unsafe) static let controller: CGPath = SVGPath.parse(controllerSVG)  // CGPath is immutable

    static let flood: CGFloat = 0.55  // share of the timeline spent flooding the outline inward

    /// Shapes to fill (each with the even-odd rule), in a y-down 24×24 space.
    public static func layers(progress raw: CGFloat) -> [CGPath] {
        let p = min(max(raw, 0), 1)
        let outer = CGRect(x: 2, y: 2, width: 20, height: 20)
        if p <= flood {
            let a = easeInOut(p / flood)
            let inset = 2.5 + a * 7.5                     // 2.5 = outline weight; 10 = fully solid
            let ring = CGMutablePath()
            ring.addPath(roundedRect(outer, 5.5))
            let inner = outer.insetBy(dx: inset, dy: inset)
            if inner.width > 0.01 {
                ring.addPath(roundedRect(inner, max(0, 3 - (inset - 2.5) * 0.4)))
            }
            return [ring, scaledController(0.85 + 0.15 * a)]
        } else {
            let b = (p - flood) / (1 - flood)
            let punched = CGMutablePath()
            punched.addPath(roundedRect(outer, 5.5))
            punched.addPath(scaledController(0.6 + 0.4 * backOut(b)))   // pops slightly past full size, then settles
            return [punched]
        }
    }

    static func scaledController(_ s: CGFloat) -> CGPath {
        let c = controllerCentre
        var t = CGAffineTransform(translationX: c.x, y: c.y).scaledBy(x: s, y: s).translatedBy(x: -c.x, y: -c.y)
        return controller.copy(using: &t) ?? controller
    }

    static func roundedRect(_ r: CGRect, _ radius: CGFloat) -> CGPath {
        let rr = min(radius, r.width / 2, r.height / 2)
        return CGPath(roundedRect: r, cornerWidth: rr, cornerHeight: rr, transform: nil)
    }

    static func easeInOut(_ t: CGFloat) -> CGFloat { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }

    static func backOut(_ t: CGFloat) -> CGFloat {
        let c1: CGFloat = 1.7, c3 = c1 + 1
        return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
    }
}

/// Minimal SVG path parser: M/m L/l H/h V/v A/a Z/z (all the icon uses).
enum SVGPath {
    static func parse(_ d: String) -> CGPath {
        let tokens = tokenize(d)
        let path = CGMutablePath()
        var i = 0
        var cur = CGPoint.zero, start = CGPoint.zero
        var cmd: Character = "M"
        func num() -> CGFloat { defer { i += 1 }; return CGFloat(Double(tokens[i])!) }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter { cmd = c; i += 1 }
            let rel = cmd.isLowercase
            switch cmd.uppercased() {
            case "M":
                let x = num(), y = num()
                cur = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                start = cur; path.move(to: cur)
                cmd = rel ? "l" : "L"
            case "L":
                let x = num(), y = num()
                cur = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                path.addLine(to: cur)
            case "H":
                let x = num(); cur.x = rel ? cur.x + x : x; path.addLine(to: cur)
            case "V":
                let y = num(); cur.y = rel ? cur.y + y : y; path.addLine(to: cur)
            case "A":
                let rx = num(), ry = num(); _ = num()
                let large = num() != 0, sweep = num() != 0
                let x = num(), y = num()
                let end = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                addArc(path, from: cur, to: end, rx: rx, ry: ry, large: large, sweep: sweep)
                cur = end
            case "Z":
                path.closeSubpath(); cur = start
            default:
                i += 1
            }
        }
        return path
    }

    static func tokenize(_ d: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "[A-Za-z]|-?(?:\\d+\\.?\\d*|\\.\\d+)")
        let ns = d as NSString
        return regex.matches(in: d, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    /// SVG elliptical arc (no rotation) → cubic Béziers, per the SVG spec's endpoint-to-centre conversion.
    static func addArc(_ path: CGMutablePath, from p0: CGPoint, to p1: CGPoint, rx rx0: CGFloat, ry ry0: CGFloat, large: Bool, sweep: Bool) {
        var rx = abs(rx0), ry = abs(ry0)
        guard rx > 0, ry > 0, p0 != p1 else { path.addLine(to: p1); return }
        let x1p = (p0.x - p1.x) / 2, y1p = (p0.y - p1.y) / 2
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 { rx *= sqrt(lambda); ry *= sqrt(lambda) }
        let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
        let den = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        let coef = (large != sweep ? 1 : -1) * sqrt(max(0, num / den))
        let cxp = coef * rx * y1p / ry, cyp = -coef * ry * x1p / rx
        let cx = cxp + (p0.x + p1.x) / 2, cy = cyp + (p0.y + p1.y) / 2
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var dTheta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && dTheta > 0 { dTheta -= 2 * .pi }
        if sweep && dTheta < 0 { dTheta += 2 * .pi }
        let n = max(1, Int(ceil(abs(dTheta) / (.pi / 2))))
        let delta = dTheta / CGFloat(n)
        let t = 4.0 / 3.0 * tan(delta / 4)
        for k in 0..<n {
            let a1 = theta1 + CGFloat(k) * delta, a2 = a1 + delta
            let s1 = CGPoint(x: cx + rx * cos(a1), y: cy + ry * sin(a1))
            let s2 = CGPoint(x: cx + rx * cos(a2), y: cy + ry * sin(a2))
            let c1 = CGPoint(x: s1.x - t * rx * sin(a1), y: s1.y + t * ry * cos(a1))
            let c2 = CGPoint(x: s2.x + t * rx * sin(a2), y: s2.y - t * ry * cos(a2))
            path.addCurve(to: s2, control1: c1, control2: c2)
        }
    }
}
