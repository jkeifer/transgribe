import FluidAudio

/// Map our `ParakeetVersion` to FluidAudio's `AsrModelVersion`.
func asrModelVersion(for version: ParakeetVersion) -> AsrModelVersion {
    switch version {
    case .v2: .v2
    case .v3: .v3
    }
}
