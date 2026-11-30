package com.ecosort.server.repository;

import com.ecosort.server.domain.Post;
import com.ecosort.server.domain.PostReaction;
import com.ecosort.server.domain.User;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface PostReactionRepo extends JpaRepository<PostReaction, Long> {
    Optional<PostReaction> findByPostAndUser(Post post, User user);
    long countByPost(Post post);
    void deleteByPostAndUser(Post post, User user);
}
