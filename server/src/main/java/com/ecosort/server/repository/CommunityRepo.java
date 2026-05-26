package com.ecosort.server.repository;

import com.ecosort.server.domain.Community;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CommunityRepo extends JpaRepository<Community, Long> {
}
