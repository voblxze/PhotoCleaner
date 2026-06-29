import Photos

struct DuplicateGroup: Identifiable {
    let id = UUID()
    let assets: [PHAsset]
    let isExactDuplicate: Bool
    let similarityScore: Double

    var bestAsset: PHAsset? {
        assets.max(by: { a, b in
            (a.pixelWidth * a.pixelHeight) < (b.pixelWidth * b.pixelHeight)
        })
    }

    var totalWastedBytes: Int64 {
        guard assets.count > 1 else { return 0 }
        let sorted = assets.sorted { $0.pixelWidth * $0.pixelHeight > $1.pixelWidth * $1.pixelHeight }
        return sorted.dropFirst().reduce(0) { total, asset in
            let resources = PHAssetResource.assetResources(for: asset)
            let size = resources.first?.value(forKey: "fileSize") as? Int64 ?? 0
            return total + size
        }
    }

    var wastedSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: totalWastedBytes, countStyle: .file)
    }
}

@Observable
final class DuplicateDetectionService {
    var duplicateGroups: [DuplicateGroup] = []
    var isProcessing = false
    var progress: Double = 0

    func findDuplicates(in assets: [PHAsset]) async {
        await MainActor.run { isProcessing = true; progress = 0; duplicateGroups = [] }
        let total = max(assets.count, 1)
        var processed = 0

        // Phase 1: Group by file size + filename
        var sizeNameGroups: [String: [PHAsset]] = [:]
        for asset in assets {
            let resources = PHAssetResource.assetResources(for: asset)
            let filename = resources.first?.originalFilename ?? ""
            let fileSize = resources.first?.value(forKey: "fileSize") as? Int64 ?? 0
            sizeNameGroups["\(fileSize)-\(filename)", default: []].append(asset)
            processed += 1
            if processed % 20 == 0 { await MainActor.run { progress = Double(processed) / Double(total) * 0.3 } }
        }

        // Phase 2: Verify with pixel dimensions
        var groups: [DuplicateGroup] = []
        let hashCandidates = sizeNameGroups.filter { $0.value.count > 1 }.flatMap { $0.value }
        let hashTotal = max(hashCandidates.count, 1)
        var sizeGroups: [String: [PHAsset]] = [:]
        for asset in hashCandidates {
            sizeGroups["\(asset.pixelWidth)x\(asset.pixelHeight)", default: []].append(asset)
        }
        for (_, group) in sizeGroups where group.count > 1 {
            groups.append(DuplicateGroup(assets: group, isExactDuplicate: true, similarityScore: 1.0))
        }

        // Phase 3: Near-duplicates via perceptual hash
        let exactIds = Set(groups.flatMap { $0.assets }.map { $0.localIdentifier })
        let remaining = assets.filter { !exactIds.contains($0.localIdentifier) }

        let phashService = PerceptualHashService()
        var hashPairs: [(PHAsset, UInt64)] = []
        for asset in remaining {
            if let phash = await phashService.computePerceptualHash(for: asset) {
                hashPairs.append((asset, phash))
            }
        }

        var used = Set<String>()
        for i in 0..<hashPairs.count {
            guard !used.contains(hashPairs[i].0.localIdentifier) else { continue }
            var similar: [PHAsset] = [hashPairs[i].0]
            for j in (i+1)..<hashPairs.count {
                guard !used.contains(hashPairs[j].0.localIdentifier) else { continue }
                let distance = hammingDistance(hashPairs[i].1, hashPairs[j].1)
                if Double(distance) / 64.0 < 0.15 {
                    similar.append(hashPairs[j].0)
                    used.insert(hashPairs[j].0.localIdentifier)
                }
            }
            if similar.count > 1 {
                used.insert(hashPairs[i].0.localIdentifier)
                groups.append(DuplicateGroup(assets: similar, isExactDuplicate: false, similarityScore: 0.85))
            }
        }

        await MainActor.run {
            duplicateGroups = groups.sorted { $0.assets.count > $1.assets.count }
            isProcessing = false; progress = 1.0
        }
    }

    private func hammingDistance(_ a: UInt64, _ b: UInt64) -> Int {
        var xor = a ^ b; var d = 0
        while xor != 0 { d += Int(xor & 1); xor >>= 1 }
        return d
    }
}
