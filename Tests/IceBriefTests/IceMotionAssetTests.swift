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

    func testV3RateAndFractureThresholds() {
        let rates: [(Double, IceIndicator.Rate)] = [
            (-8.0, .freezing), (-7.9, .cooling), (-2.5, .cooling), (-2.4, .stable),
            (0, .stable), (2.4, .stable), (2.5, .thaw), (7.9, .thaw), (8.0, .fast)
        ]
        for (change, rate) in rates {
            XCTAssertEqual(IceIndicator.Rate(change: change), rate)
        }

        XCTAssertEqual(IceIndicator.crackPosition(17.9), 0)
        XCTAssertEqual(IceIndicator.crackPosition(18), 15)
        XCTAssertEqual(IceIndicator.crackPosition(27.9), 15)
        XCTAssertEqual(IceIndicator.crackPosition(28), 31)
        XCTAssertEqual(IceIndicator.Sequence.strata.frameName(at: 0), "ice-strata-10.jpg")
        XCTAssertEqual(IceIndicator.Sequence.strata.frameName(at: 100), "ice-strata-98.jpg")
    }

    func testEveryIndicatorPoseIsBundled() throws {
        let depth = (0...100).map { IceIndicator.Sequence.strata.frameName(at: Double($0)) }
        let cracks = (0...31).map { IceIndicator.Sequence.rift.frameName(at: Double($0)) }
        let names = Set(depth + cracks)
        XCTAssertEqual(names.count, 45 + 32)
        for name in names {
            let image = try XCTUnwrap(IceBundleImageLoader.image(named: name)?.cgImage, name)
            XCTAssertEqual(image.width, 432)
            XCTAssertEqual(image.height, 268)
        }
        for band in IceThermalBand.allCases {
            let poster = try XCTUnwrap(IceBundleImageLoader.image(named: band.posterName)?.cgImage, band.posterName)
            XCTAssertEqual(poster.width, 384)
            XCTAssertEqual(poster.height, 384)
        }
        for rate in IceIndicator.Rate.allCases {
            let poster = try XCTUnwrap(IceBundleImageLoader.image(named: rate.poster)?.cgImage, rate.poster)
            XCTAssertEqual(poster.width, 432)
            XCTAssertEqual(poster.height, 268)
        }
    }

    func testV3IndicatorExamplesCoverAllFiveRates() {
        let rates = IceIndicatorExample.rate.values.map { IceIndicator.Rate(change: Double($0)) }
        XCTAssertEqual(rates, IceIndicator.Rate.allCases)
        XCTAssertEqual(IceIndicatorExample.crack.values.map { IceIndicator.crackPosition(Double($0)) }, [0, 15, 31])
    }

    func testAllLoopsAreDistinctPlayableAndSilentWithMatchingPosters() async throws {
        var urls = Set<URL>()
        for band in IceThermalBand.allCases {
            let url = try XCTUnwrap(band.loopURL, band.iceAssetName)
            XCTAssertTrue(urls.insert(url).inserted)
            try await checkLoop(url, poster: band.posterName, width: 384, height: 384,
                                seconds: band.representativeTemperature > 5 ? 4 : 6)
        }
        for rate in IceIndicator.Rate.allCases {
            let url = try XCTUnwrap(rate.loop, rate.rawValue)
            XCTAssertTrue(urls.insert(url).inserted)
            try await checkLoop(url, poster: rate.poster, width: 432, height: 268,
                                seconds: rate == .fast ? 2 : 4)
        }
    }

    private func checkLoop(_ url: URL, poster name: String, width: Int, height: Int, seconds: Double) async throws {
        let poster = try XCTUnwrap(UIImage(named: name)?.cgImage, name)
        XCTAssertEqual(poster.width, width)
        XCTAssertEqual(poster.height, height)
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
        XCTAssertEqual(duration.seconds, seconds, accuracy: 0.01, name)
    }
}
