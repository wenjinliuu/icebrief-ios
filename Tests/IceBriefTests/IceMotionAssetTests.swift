import AVFoundation
import UIKit
import XCTest
@testable import IceBrief

final class IceMotionAssetTests: XCTestCase {
    func testBandAssetsAtExactBoundaries() {
        let cases: [(Double, String)] = [
            (-50, "ice-deep-freeze"), (-30.1, "ice-deep-freeze"),
            (-30, "ice-hard-frost"), (-15.1, "ice-hard-frost"),
            (-15, "ice-light-chill"), (-5.1, "ice-light-chill"),
            (-5, "ice-neutral"), (0, "ice-neutral"), (5, "ice-neutral"),
            (5.1, "ice-early-thaw"), (15, "ice-early-thaw"),
            (15.1, "ice-warming"), (30, "ice-warming"),
            (30.1, "ice-boiling"), (50, "ice-boiling"),
        ]
        for (temperature, asset) in cases {
            XCTAssertEqual(IceThermalBand.from(temperature: temperature).iceAssetName, asset, "\(temperature)°")
        }
    }

    func testAllBandsHaveDistinctPlayableSilentLoopsAndMatchingPosters() async throws {
        var urls = Set<URL>()
        for band in IceThermalBand.allCases {
            let name = band.iceAssetName
            let url = try XCTUnwrap(band.loopURL, name)
            XCTAssertTrue(urls.insert(url).inserted, name)
            let poster = try XCTUnwrap(UIImage(named: band.posterName)?.cgImage, name)
            XCTAssertEqual(poster.width, 304)
            XCTAssertEqual(poster.height, 304)

            let asset = AVURLAsset(url: url)
            let playable = try await asset.load(.isPlayable)
            let duration = try await asset.load(.duration)
            let video = try await asset.loadTracks(withMediaType: .video)
            let audio = try await asset.loadTracks(withMediaType: .audio)
            XCTAssertTrue(playable, name)
            XCTAssertEqual(video.count, 1, name)
            XCTAssertTrue(audio.isEmpty, name)
            let track = try XCTUnwrap(video.first)
            let size = try await track.load(.naturalSize)
            XCTAssertEqual(size, CGSize(width: poster.width, height: poster.height), name)
            let isWarm = band.representativeTemperature > 5
            XCTAssertEqual(duration.seconds, isWarm ? 4 : 6, accuracy: 0.01, name)
        }
    }
}
