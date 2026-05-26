package com.ecosort.server.repository;

import com.ecosort.server.domain.Community;
import com.ecosort.server.domain.CommunityEvent;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface EventRepo extends JpaRepository<CommunityEvent, Long> {
    List<CommunityEvent> findByCommunityOrderByStartTimeAsc(Community community);
}
