/// Remote network data source abstraction
abstract class RemoteDataSource {
  Future<bool> checkHealth();
}
