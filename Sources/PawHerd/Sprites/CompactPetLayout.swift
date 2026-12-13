import Foundation

/// Pixel cuts for a front view with hanging arms and two short feet.
/// Coordinates belong to the source grid. Art with overlapping wings uses explicit parts instead.
struct CompactPetLayout {
    let handRows: ClosedRange<Int>
    let torsoColumns: ClosedRange<Int>
    let shoulderRow: Int
    let footRow: Int
    let leftHip, rightHip: Int
    let gripRow: Int

    func artwork(from rows: [String]) -> LayeredPetArtwork {
        let source = rows.map(Array.init)
        let width = source[0].count, height = source.count
        var torso = source
        var parts: [LayeredPetArtwork.Part] = []
        for side in [-1, 1] {
            let left = side == -1
            let seam = left ? torsoColumns.lowerBound : torsoColumns.upperBound
            let handCols = left ? 0...seam : seam...(width-1)
            let hip = left ? leftHip : rightHip
            let footCols = left ? 0...(width/2-1) : (width/2)...(width-1)
            func cut(_ ys: ClosedRange<Int>, _ xs: ClosedRange<Int>) -> [String] {
                ys.map { String(source[$0][xs]) }
            }
            parts.append(.init(.hand, side: side, x: handCols.lowerBound, y: handRows.lowerBound,
                               pivotX: seam, pivotY: shoulderRow, rows: cut(handRows, handCols)))
            parts.append(.init(.foot, side: side, x: footCols.lowerBound, y: footRow,
                               pivotX: hip, pivotY: footRow, rows: cut(footRow...(height-1), footCols)))
            for y in handRows {
                for x in handCols { torso[y][x] = "." }
                torso[y][seam] = "K"
            }
        }
        // The last torso row is the belly seam. Moving a foot reveals a closed outline.
        for x in 0..<width where torso[footRow-1][x] != "." { torso[footRow-1][x] = "K" }
        torso.removeLast(height-footRow)
        parts.append(.init(.body, side: 0, x: 0, y: 0, pivotX: width/2, pivotY: shoulderRow,
                           rows: torso.map { String($0) }))
        return LayeredPetArtwork(width: width, height: height, density: 1, parts: parts,
                                 neutralRows: rows, ceilingContact: gripRow, footLift: 1, gripAngle: 125)
    }
}
