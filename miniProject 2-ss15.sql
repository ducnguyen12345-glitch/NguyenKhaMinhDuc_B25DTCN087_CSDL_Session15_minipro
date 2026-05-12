CREATE DATABASE ss15_social_network_db;
USE ss15_social_network_db;

-- 1. TABLE USERS

CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


-- 2. TABLE POSTS

CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_posts_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- FULLTEXT SEARCH

ALTER TABLE posts
ADD FULLTEXT(content);

-- 3. TABLE COMMENTS

CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_comments_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    CONSTRAINT fk_comments_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);


-- 4. TABLE LIKES

CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    post_id INT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_user_post
    UNIQUE(user_id, post_id),

    CONSTRAINT fk_likes_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_likes_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id)
);


-- 5. TABLE FRIENDS

CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    friend_id INT NOT NULL,

    status VARCHAR(20)
    CHECK(status IN ('pending', 'accepted')),

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_not_self_friend
    CHECK(user_id <> friend_id),

    CONSTRAINT fk_friends_user
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_friends_friend
    FOREIGN KEY (friend_id)
    REFERENCES users(user_id)
);


-- 6. TABLE POST LOGS

CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


INSERT INTO users(username, password, email)
VALUES
('alice', '123456', 'alice@gmail.com'),
('bob', '123456', 'bob@gmail.com'),
('charlie', '123456', 'charlie@gmail.com');


INSERT INTO posts(user_id, content)
VALUES
(1, 'Hello everyone'),
(2, 'Learning MySQL'),
(3, 'Social network project');


INSERT INTO comments(post_id, user_id, content)
VALUES
(1, 2, 'Nice post'),
(1, 3, 'Very good');


INSERT INTO likes(user_id, post_id)
VALUES
(1, 2),
(2, 1),
(3, 1);

INSERT INTO friends(user_id, friend_id, status)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending');

-- 1
create view view_user_info
as select user_id, username, email, created_at
from users;

select * from view_user_info;
    
-- 2
Delimiter //
create procedure sp_add_user(
	in  p_username VARCHAR(50), 
    in p_password VARCHAR(255), 
    in p_email VARCHAR(100)
)

begin
	declare username_count int;
    declare email_count int;
    
    select count(*) into username_count
    from users
    where username = p_username;
    
    select count(*) into email_count
    from users
    where email = p_email;
    
    if username_count > 0 then
		signal sqlstate '45000'
        set message_text = 'Tên đã đã tồn tại';
    elseif email_count > 0 then
		signal sqlstate '45000'
        set message_text = 'Email đã tồn tại';
    else
		insert into users(username, password, email)
        values	(p_username, p_password, p_email);
	end if;
end //
Delimiter ;

call sp_add_user('alice', '123456', 'david@gmail.com');


-- FUNCTION 3 : TRIGGER LIKE INSERT
delimiter //

create trigger tg_after_like_insert
after insert on likes
for each row

begin

	update posts
    set like_count = like_count + 1
    where post_id = new.post_id;

end //

delimiter ;


delimiter //

create trigger tg_after_like_delete
after delete on likes
for each row

begin

	update posts
    set like_count =
		case
			when like_count > 0 then like_count - 1
            else 0
		end
	where post_id = old.post_id;

end //

delimiter ;


delimiter //

create trigger tg_after_comment_insert
after insert on comments
for each row

begin

	update posts
    set comment_count = comment_count + 1
    where post_id = new.post_id;

end //

delimiter ;



delimiter //

create trigger tg_after_comment_delete
after delete on comments
for each row

begin

	update posts
    set comment_count =
		case
			when comment_count > 0 then comment_count - 1
            else 0
		end
	where post_id = old.post_id;

end //

delimiter ;


delimiter //

create procedure sp_user_activity_report()

begin

	select
		u.user_id,
        u.username,

		count(distinct p.post_id) as total_posts,
        count(distinct l.like_id) as total_likes,
        count(distinct c.comment_id) as total_comments

	from users u

	left join posts p
	on u.user_id = p.user_id

	left join likes l
	on p.post_id = l.post_id

	left join comments c
	on p.post_id = c.post_id

	group by u.user_id, u.username;

end //

delimiter ;

-- TEST

call sp_user_activity_report();



delimiter //

create procedure sp_delete_user(
	in p_user_id int
)

begin

	declare exit handler for sqlexception
	begin
		rollback;
        
        select 'Delete failed - rollback' as message;
	end;

	start transaction;

		-- Xóa likes
		delete from likes
        where user_id = p_user_id
        or post_id in (
			select post_id
            from posts
            where user_id = p_user_id
        );

		-- Xóa comments
        delete from comments
        where user_id = p_user_id
        or post_id in (
			select post_id
            from posts
            where user_id = p_user_id
        );

		-- Xóa friends
        delete from friends
        where user_id = p_user_id
        or friend_id = p_user_id;

		-- Xóa posts
        delete from posts
        where user_id = p_user_id;

		-- Xóa user
        delete from users
        where user_id = p_user_id;

	commit;

	select 'Delete success' as message;

end //

delimiter ;

-- TEST

call sp_delete_user(3);



delimiter //

create trigger tg_before_friend_insert
before insert on friends
for each row

begin

	-- Không tự kết bạn
	if new.user_id = new.friend_id then
    
		signal sqlstate '45000'
        set message_text = 'Cannot friend yourself';
        
	end if;

	-- Kiểm tra trùng
	if exists (
		select *
        from friends
        where user_id = new.user_id
        and friend_id = new.friend_id
	) then
    
		signal sqlstate '45000'
        set message_text = 'Friend request already exists';
        
	end if;

	-- Kiểm tra đảo chiều
	if exists (
		select *
        from friends
        where user_id = new.friend_id
        and friend_id = new.user_id
	) then
    
		signal sqlstate '45000'
        set message_text = 'Reverse friend request already exists';
        
	end if;

end //

delimiter ;

-- TEST

insert into friends(user_id, friend_id, status)
values(2, 1, 'pending');



delimiter //

create trigger tg_after_post_delete
after delete on posts
for each row

begin

	insert into post_logs(post_id, post_content)
    values(old.post_id, old.content);

end //

delimiter ;



delete from posts
where post_id = 2;

-- KIỂM TRA DỮ LIỆU

select * from users;
select * from posts;
select * from comments;
select * from likes;
select * from friends;
select * from post_logs;