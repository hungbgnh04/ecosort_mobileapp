package com.ecosort.server.repository;

import com.ecosort.server.domain.Community;
import com.ecosort.server.domain.CommunityMember;
import com.ecosort.server.domain.User;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface CommunityMemberRepo extends JpaRepository<CommunityMember, Long> {
    Optional<CommunityMember> findByCommunityAndUser(Community community, User user);
    List<CommunityMember> findByUser(User user);
    List<CommunityMember> findByCommunityAndStatusOrderByJoinedAtAsc(Community community, String status);
    long countByCommunityAndStatus(Community community, String status);
}
