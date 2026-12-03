import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/pagination.dart';
import '../../../profile/data/models/profile_dto.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/entities/discovery_filter.dart';
import '../../domain/repositories/discovery_repository.dart';

class ApiDiscoveryRepository implements DiscoveryRepository {
  ApiDiscoveryRepository(this._client);

  final ApiClient _client;

  @override
  Future<Paginated<UserProfile>> getCandidates({
    DiscoveryFilter filter = const DiscoveryFilter(),
    PageRequest page = const PageRequest(limit: 10),
    String? search,
  }) async {
    final q = search?.trim();
    final data = await _client.get(
      ApiEndpoints.discovery,
      query: {
        ...filter.toQuery(),
        ...page.toQuery(),
        if (q != null && q.isNotEmpty) 'q': q,
        if (q != null && q.isNotEmpty) 'search': q,
      },
    );
    return Paginated.fromJson(
      data,
      (json) => UserProfileDto.fromJson(json).toEntity(),
    );
  }
}
