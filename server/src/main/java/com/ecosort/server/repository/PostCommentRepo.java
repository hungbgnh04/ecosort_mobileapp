package com.ecosort.server.repository;

import com.ecosort.server.domain.Post;
import com.ecosort.server.domain.PostComment;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PostCommentRepo extends JpaRepository<PostComment, Long> {
    List<PostComment> findByPostAndStatusOrderByCreatedAtDesc(Post post, String status);
    long countByPostAndStatus(Post post, String status);
}
