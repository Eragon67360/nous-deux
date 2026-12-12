/// Riverpod 3 retries a failing provider on its own, with a backoff, and
/// holds its future until it gives up. The app already shows its errors and
/// offers to try again (the profile that can't load, the lists, the map), so
/// a failure shows at once, as it did before Riverpod 3.
Duration? noProviderRetry(int retryCount, Object error) => null;
