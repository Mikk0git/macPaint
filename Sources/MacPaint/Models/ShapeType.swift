import Foundation
import CoreGraphics

enum ShapeType: String, CaseIterable, Sendable {
    case line = "Line"
    case curve = "Curve"
    case oval = "Oval"
    case rectangle = "Rectangle"
    case roundedRectangle = "Rounded rectangle"
    case polygon = "Polygon"
    case triangle = "Triangle"
    case rightTriangle = "Right triangle"
    case diamond = "Diamond"
    case pentagon = "Pentagon"
    case hexagon = "Hexagon"
    case rightArrow = "Right arrow"
    case leftArrow = "Left arrow"
    case upArrow = "Up arrow"
    case downArrow = "Down arrow"
    case fourPointStar = "Four-point star"
    case fivePointStar = "Five-point star"
    case sixPointStar = "Six-point star"
    case roundedRectCallout = "Rounded rectangular callout"
    case ovalCallout = "Oval callout"
    case cloudCallout = "Cloud callout"
    case heart = "Heart"
    case lightning = "Lightning"

    var isOpenStrokeOnly: Bool {
        self == .line || self == .curve
    }
}

enum ShapeMediumStyle: String, CaseIterable, Sendable {
    case none = "None"
    case solid = "Solid color"
    case crayon = "Crayon"
    case marker = "Marker"
    case oil = "Oil"
    case naturalPencil = "Natural pencil"
    case watercolor = "Watercolor"
}

/// Represents a shape currently being positioned/resized on the canvas before committing.
struct ActiveShape {
    var type: ShapeType
    var rect: CGRect
    /// For `.line` and `.curve`, start & end points in canvas pixel space.
    var startPoint: CGPoint
    var endPoint: CGPoint
    /// For `.curve` (2-stage cubic Bézier bends).
    var controlPoint1: CGPoint
    var controlPoint2: CGPoint
    /// 0 = dragging base line, 1 = bending CP1, 2 = bending CP2
    var curveStage: Int = 0
    /// For `.polygon`, vertices in canvas pixel space.
    var polygonPoints: [CGPoint] = []
    var polygonClosed: Bool = false
    /// Whether drawn with right mouse button (swaps Color 1 & Color 2).
    var swappedColors: Bool = false
}

/// Active text editing box on the canvas.
struct ActiveTextBox {
    var rect: CGRect
    var text: String = ""
}
