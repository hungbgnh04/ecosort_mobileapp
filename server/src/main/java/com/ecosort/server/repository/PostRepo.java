package com.ecosort.server.repository;

import com.ecosort.server.domain.Community;
import com.ecosort.server.domain.Post;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PostRepo extends JpaRepository<Post, Long> {
    List<Post> findByCommunityAndStatusOrderByCreatedAtDesc(Community community, String status);
    List<Post> findByCommunityOrderByCreatedAtDesc(Community community);
}
